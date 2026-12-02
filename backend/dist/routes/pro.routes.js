"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.sanitizeProviderBindingOverrides = sanitizeProviderBindingOverrides;
exports.resolveBindings = resolveBindings;
exports.syncLaundryOwnership = syncLaundryOwnership;
const client_1 = require("@prisma/client");
const crypto_1 = require("crypto");
const express_1 = require("express");
const zod_1 = require("zod");
const db_1 = require("../db");
const async_handler_1 = require("../utils/async-handler");
const http_1 = require("../utils/http");
const notifications_1 = require("../utils/notifications");
const serializers_1 = require("../utils/serializers");
const router = (0, express_1.Router)();
const proProfileSchema = zod_1.z.object({
    userId: zod_1.z.string().min(1),
    type: zod_1.z.nativeEnum(client_1.ProProfileType),
    activeModules: zod_1.z.array(zod_1.z.nativeEnum(client_1.ProModule)).min(1),
    businessName: zod_1.z.string().trim().min(2),
    avatarUrl: zod_1.z.string().trim().optional().nullable(),
    isOnline: zod_1.z.boolean().optional(),
    isVerified: zod_1.z.boolean().optional(),
});
const claimDeliverySchema = zod_1.z.object({
    orderId: zod_1.z.string().min(1),
});
const claimRideSchema = zod_1.z.object({
    rideId: zod_1.z.string().min(1),
});
const updateDeliveryStatusSchema = zod_1.z.object({
    orderId: zod_1.z.string().min(1),
    status: zod_1.z.nativeEnum(client_1.OrderStatus),
});
const updateRideStatusSchema = zod_1.z.object({
    rideId: zod_1.z.string().min(1),
    status: zod_1.z.nativeEnum(client_1.RideStatus),
});
const updateShopOrderStatusSchema = zod_1.z.object({
    orderId: zod_1.z.string().min(1),
    status: zod_1.z.nativeEnum(client_1.OrderStatus),
});
const updateProviderOrderStatusSchema = zod_1.z.object({
    orderId: zod_1.z.string().min(1),
    status: zod_1.z.nativeEnum(client_1.OrderStatus),
});
const updateDoctorAppointmentStatusSchema = zod_1.z.object({
    appointmentId: zod_1.z.string().min(1),
    status: zod_1.z.nativeEnum(client_1.AppointmentStatus),
});
const updateOnlineStatusSchema = zod_1.z.object({
    isOnline: zod_1.z.boolean(),
});
const updateProAvatarSchema = zod_1.z.object({
    avatarUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
});
const updateShopAvailabilitySchema = zod_1.z.object({
    module: zod_1.z.enum(['shopping', 'food', 'pharmacy']),
    targetId: zod_1.z.string().min(1),
    enabled: zod_1.z.boolean(),
});
const createShoppingStoreSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(2).max(120).optional(),
    tagline: zod_1.z.string().trim().max(160).optional().or(zod_1.z.literal('')),
    description: zod_1.z.string().trim().max(800).optional().or(zod_1.z.literal('')),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
});
const createRestaurantSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(2).max(120).optional(),
    cuisine: zod_1.z.string().trim().min(2).max(80).optional(),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
});
const redeemRestaurantSchema = zod_1.z.object({
    code: zod_1.z.string().trim().min(4).max(32),
});
const createPharmacyBusinessSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(2).max(120).optional(),
});
const createHomeServiceProviderSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(2).max(120).optional(),
    title: zod_1.z.string().trim().max(120).optional().or(zod_1.z.literal('')),
    categoryId: zod_1.z.string().trim().min(1).optional(),
    startingPrice: zod_1.z.coerce.number().positive().max(100000).optional(),
    yearsExperience: zod_1.z.string().trim().max(80).optional().or(zod_1.z.literal('')),
    responseTime: zod_1.z.string().trim().max(60).optional().or(zod_1.z.literal('')),
    location: zod_1.z.string().trim().max(120).optional().or(zod_1.z.literal('')),
    contactPhone: zod_1.z.string().trim().max(40).optional().or(zod_1.z.literal('')),
    about: zod_1.z.string().trim().max(800).optional().or(zod_1.z.literal('')),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    services: zod_1.z.array(zod_1.z.string().trim().min(1).max(80)).max(24).optional(),
    highlights: zod_1.z.array(zod_1.z.string().trim().min(1).max(120)).max(12).optional(),
    serviceZone: zod_1.z
        .object({
        enabled: zod_1.z.boolean().optional(),
        centerLatitude: zod_1.z.coerce.number().min(-90).max(90).optional().nullable(),
        centerLongitude: zod_1.z.coerce.number().min(-180).max(180).optional().nullable(),
        radiusKm: zod_1.z.coerce.number().positive().max(120).optional(),
    })
        .optional(),
    houseHelpConfig: zod_1.z
        .object({
        bookingTypes: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        shiftDurations: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        homeSizes: zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(8).optional(),
        arrivalTargets: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        supplyModes: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
    })
        .optional(),
});
const ECOLOGICAL_CLEANING_CATEGORY = {
    id: 'hs-ecological-cleaning',
    name: 'Ecological Cleaning',
    slug: 'ecological-cleaning',
    description: 'Eco-friendly car wash, living room and furniture cleaning, office cleaning, post-construction cleaning, and ecological disinfection.',
    iconKey: 'cleaning',
    colorHex: '#2F9E44',
    sortOrder: 8,
    active: true,
};
const laundryServiceConfigItemSchema = zod_1.z.object({
    id: zod_1.z.string().trim().max(40).optional().or(zod_1.z.literal('')),
    label: zod_1.z.string().trim().min(1).max(80),
    price: zod_1.z.coerce.number().positive().max(100000),
    category: zod_1.z.enum(['unit', 'group']).optional(),
    spec: zod_1.z.string().trim().max(160).optional().or(zod_1.z.literal('')),
});
const laundryServiceBookingConfigSchema = zod_1.z.object({
    itemCatalog: zod_1.z.array(laundryServiceConfigItemSchema).min(1).max(24).optional(),
    pickupSlots: zod_1.z.array(zod_1.z.string().trim().min(3).max(40)).min(1).max(12).optional(),
    turnaroundHours: zod_1.z.coerce.number().int().min(1).max(168).optional(),
    minNoticeHours: zod_1.z.coerce.number().int().min(0).max(72).optional(),
    maxAdvanceDays: zod_1.z.coerce.number().int().min(1).max(30).optional(),
    taxRatePercent: zod_1.z.coerce.number().min(0).max(40).optional(),
    deliveryFee: zod_1.z.coerce.number().min(0).max(100000).optional(),
});
const createLaundryServiceSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(2).max(120),
    description: zod_1.z.string().trim().max(320).optional().or(zod_1.z.literal('')),
    price: zod_1.z.coerce.number().positive().max(100000),
    unit: zod_1.z.string().trim().min(2).max(40),
    iconUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    bookingConfig: laundryServiceBookingConfigSchema.optional(),
});
const updateLaundryServiceSchema = zod_1.z
    .object({
    name: zod_1.z.string().trim().min(2).max(120).optional(),
    description: zod_1.z.string().trim().max(320).optional().or(zod_1.z.literal('')),
    price: zod_1.z.coerce.number().positive().max(100000).optional(),
    unit: zod_1.z.string().trim().min(2).max(40).optional(),
    iconUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    active: zod_1.z.boolean().optional(),
    bookingConfig: laundryServiceBookingConfigSchema.optional(),
})
    .refine((value) => Object.values(value).some((entry) => entry !== undefined), {
    message: 'At least one laundry service field must be supplied.',
});
const createShoppingProductSchema = zod_1.z.object({
    module: zod_1.z.enum(['shopping', 'pharmacy']).optional(),
    storeId: zod_1.z.string().min(1).optional(),
    businessName: zod_1.z.string().trim().max(120).optional().or(zod_1.z.literal('')),
    categoryName: zod_1.z.string().trim().min(2).max(80),
    name: zod_1.z.string().trim().min(2).max(120),
    brand: zod_1.z.string().trim().max(120).optional().or(zod_1.z.literal('')),
    description: zod_1.z.string().trim().min(4).max(800),
    price: zod_1.z.number().positive(),
    originalPrice: zod_1.z.number().positive().nullable().optional(),
    unit: zod_1.z.string().trim().max(40).optional().or(zod_1.z.literal('')),
    badge: zod_1.z.string().trim().max(40).optional().or(zod_1.z.literal('')),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    imageUrls: zod_1.z.array(zod_1.z.string().trim().url()).max(8).optional(),
    colors: zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(20).optional(),
    sizes: zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(20).optional(),
    tags: zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(20).optional(),
    features: zod_1.z.array(zod_1.z.string().trim().min(1).max(120)).max(30).optional(),
    dosage: zod_1.z.string().trim().max(120).optional().or(zod_1.z.literal('')),
    packageSize: zod_1.z.string().trim().max(80).optional().or(zod_1.z.literal('')),
    requiresPrescription: zod_1.z.boolean().optional(),
    isOrganic: zod_1.z.boolean().optional(),
    inStock: zod_1.z.boolean().optional(),
});
const updateShoppingProductStockSchema = zod_1.z.object({
    module: zod_1.z.enum(['shopping', 'pharmacy']).optional(),
    inStock: zod_1.z.boolean(),
});
const updateProviderAvailabilitySchema = zod_1.z.object({
    module: zod_1.z.enum(['services', 'laundry']),
    targetId: zod_1.z.string().min(1),
    enabled: zod_1.z.boolean(),
});
const updateProviderBindingsSchema = zod_1.z
    .object({
    providerIds: zod_1.z.array(zod_1.z.string().min(1)).optional(),
    laundryServiceIds: zod_1.z.array(zod_1.z.string().min(1)).optional(),
})
    .refine((value) => value.providerIds !== undefined || value.laundryServiceIds !== undefined, {
    message: 'At least one provider binding list must be supplied.',
});
const updateDoctorAvailabilitySchema = zod_1.z.object({
    doctorId: zod_1.z.string().min(1),
    enabled: zod_1.z.boolean(),
});
const hoursSchema = zod_1.z.object({
    weekdays: zod_1.z.string().trim().max(120),
    saturday: zod_1.z.string().trim().max(120),
    sunday: zod_1.z.string().trim().max(120),
});
const settingsModesSchema = zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(8);
const updateProviderSettingsSchema = zod_1.z.object({
    providerId: zod_1.z.string().min(1),
    location: zod_1.z.string().trim().max(120).optional(),
    contactPhone: zod_1.z.string().trim().max(40).optional(),
    responseTime: zod_1.z.string().trim().max(60).optional(),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    services: zod_1.z.array(zod_1.z.string().trim().min(1).max(80)).max(24).optional(),
    bookingModes: settingsModesSchema.optional(),
    availability: hoursSchema.optional(),
    serviceZone: zod_1.z
        .object({
        enabled: zod_1.z.boolean().optional(),
        centerLatitude: zod_1.z.coerce.number().min(-90).max(90).optional().nullable(),
        centerLongitude: zod_1.z.coerce.number().min(-180).max(180).optional().nullable(),
        radiusKm: zod_1.z.coerce.number().positive().max(120).optional(),
    })
        .optional(),
    houseHelpConfig: zod_1.z
        .object({
        bookingTypes: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        shiftDurations: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        homeSizes: zod_1.z.array(zod_1.z.string().trim().min(1).max(40)).max(8).optional(),
        arrivalTargets: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
        supplyModes: zod_1.z.array(zod_1.z.string().trim().min(1).max(60)).max(8).optional(),
    })
        .optional(),
});
const updateDoctorSettingsSchema = zod_1.z.object({
    doctorId: zod_1.z.string().min(1),
    location: zod_1.z.string().trim().max(120).optional(),
    contactPhone: zod_1.z.string().trim().max(40).optional(),
    contactWhatsApp: zod_1.z.string().trim().max(40).optional(),
    imageUrl: zod_1.z.string().trim().url().optional().or(zod_1.z.literal('')),
    careModes: settingsModesSchema.optional(),
    services: settingsModesSchema.optional(),
    specialty: zod_1.z.string().trim().min(2).max(100).optional(),
    workingHours: zod_1.z.record(zod_1.z.string()).optional(),
});
function serializeProProfile(profile) {
    return {
        id: profile.id,
        userId: profile.userId,
        type: profile.type.toLowerCase(),
        activeModules: profile.activeModules.map((module) => module.toLowerCase()),
        businessName: profile.businessName,
        avatarUrl: profile.avatarUrl,
        bindings: normalizeBindings(profile.bindings),
        isOnline: profile.isOnline,
        isVerified: profile.isVerified,
        createdAt: profile.createdAt,
        updatedAt: profile.updatedAt,
    };
}
const terminalOrderStatuses = [
    client_1.OrderStatus.COMPLETED,
    client_1.OrderStatus.CANCELLED,
    client_1.OrderStatus.REFUNDED,
];
const liveOrderStatuses = [
    client_1.OrderStatus.PENDING,
    client_1.OrderStatus.CONFIRMED,
    client_1.OrderStatus.PROCESSING,
    client_1.OrderStatus.DISPATCHED,
    client_1.OrderStatus.IN_PROGRESS,
];
const HOUSE_HELP_MAX_MATCH_RADIUS_KM = 1;
const HOME_CARE_APPOINTMENT_TYPES = [
    'home_visit',
    'phone_advice',
    'video_support',
    'nursing_visit',
    'elderly_monitoring',
    'post_op_care',
];
function homeCareAppointmentFilter() {
    return {
        OR: [
            { appointmentType: { startsWith: 'home_' } },
            { appointmentType: { in: HOME_CARE_APPOINTMENT_TYPES } },
        ],
    };
}
function startOfToday() {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), now.getDate());
}
function formatCurrency(value) {
    return `DJF ${(value ?? 0).toFixed(2)}`;
}
function formatModule(value) {
    return value
        .toLowerCase()
        .split('_')
        .map((part) => part[0].toUpperCase() + part.slice(1))
        .join(' ');
}
function orderNotificationModule(moduleType) {
    switch (moduleType) {
        case client_1.ModuleType.FOOD:
            return client_1.NotificationModule.FOOD;
        case client_1.ModuleType.SHOPPING:
            return client_1.NotificationModule.SHOPPING;
        case client_1.ModuleType.PHARMACY:
            return client_1.NotificationModule.PHARMACY;
        case client_1.ModuleType.HOME_SERVICES:
        case client_1.ModuleType.HOUSE_HELP:
            return client_1.NotificationModule.HOME_SERVICES;
        case client_1.ModuleType.LAUNDRY:
            return client_1.NotificationModule.LAUNDRY;
        case client_1.ModuleType.HOTEL:
            return client_1.NotificationModule.HOTEL;
        case client_1.ModuleType.GROCERY:
            return client_1.NotificationModule.GROCERY;
        default:
            return client_1.NotificationModule.ORDERS;
    }
}
function orderNotificationType(moduleType) {
    if (moduleType === client_1.ModuleType.LAUNDRY) {
        return client_1.NotificationType.LAUNDRY;
    }
    return client_1.NotificationType.ORDER;
}
function orderRouteForModule(moduleType, orderId) {
    switch (moduleType) {
        case client_1.ModuleType.FOOD:
            return `/food/tracking/${orderId}`;
        case client_1.ModuleType.SHOPPING:
            return `/shopping/order/${orderId}`;
        case client_1.ModuleType.PHARMACY:
            return `/pharmacy/order/${orderId}`;
        case client_1.ModuleType.HOME_SERVICES:
        case client_1.ModuleType.HOUSE_HELP:
            return `/home-services/booking/${orderId}`;
        case client_1.ModuleType.LAUNDRY:
            return `/laundry/tracking/${orderId}`;
        case client_1.ModuleType.HOTEL:
            return `/hotel/order/${orderId}`;
        default:
            return '/orders';
    }
}
async function notifyOrderLifecycle(params) {
    const statusLabel = formatModule(params.status);
    const moduleLabel = formatModule(params.moduleType).toLowerCase();
    const isHomeServiceLifecycle = params.moduleType === client_1.ModuleType.HOME_SERVICES ||
        params.moduleType === client_1.ModuleType.HOUSE_HELP;
    const title = params.event === 'claimed'
        ? `${formatModule(params.moduleType)} delivery assigned`
        : isHomeServiceLifecycle
            ? (() => {
                switch (params.status) {
                    case client_1.OrderStatus.CONFIRMED:
                        return 'Booking confirmed';
                    case client_1.OrderStatus.DISPATCHED:
                        return 'Provider on the way';
                    case client_1.OrderStatus.COMPLETED:
                        return 'Work completed';
                    default:
                        return `${formatModule(params.moduleType)} order update`;
                }
            })()
            : `${formatModule(params.moduleType)} order update`;
    const body = params.event === 'claimed'
        ? `A courier accepted your ${moduleLabel} order. Status: ${statusLabel}.`
        : isHomeServiceLifecycle
            ? (() => {
                switch (params.status) {
                    case client_1.OrderStatus.CONFIRMED:
                        return `Your ${moduleLabel} booking is confirmed.`;
                    case client_1.OrderStatus.DISPATCHED:
                        return `Your ${moduleLabel} provider is on the way.`;
                    case client_1.OrderStatus.IN_PROGRESS:
                        return `Your ${moduleLabel} provider has started the work.`;
                    case client_1.OrderStatus.COMPLETED:
                        return `Your ${moduleLabel} service is marked as completed.`;
                    default:
                        return `Your ${moduleLabel} order is now ${statusLabel}.`;
                }
            })()
            : `Your ${moduleLabel} order is now ${statusLabel}.`;
    const route = orderRouteForModule(params.moduleType, params.orderId);
    try {
        await (0, notifications_1.createBackendNotification)({
            userId: params.userId,
            type: orderNotificationType(params.moduleType),
            module: orderNotificationModule(params.moduleType),
            title,
            body,
            route,
            dedupeKey: `pro-order:${params.orderId}:${params.status}:${params.event}`,
            metadata: {
                orderId: params.orderId,
                moduleType: params.moduleType,
                status: params.status,
                source: 'pro_status_flow',
            },
        });
    }
    catch (error) {
        console.error('[PRO NOTIFY] Failed to send order lifecycle notification', {
            orderId: params.orderId,
            status: params.status,
            event: params.event,
            error: error instanceof Error ? error.message : String(error),
        });
    }
    // Keep the super admin informed when an order goes south (cancellation or
    // refund) — routine forward progress stays customer-facing only.
    if (params.status === client_1.OrderStatus.CANCELLED ||
        params.status === client_1.OrderStatus.REFUNDED) {
        await (0, notifications_1.notifySuperAdmins)({
            title: params.status === client_1.OrderStatus.REFUNDED
                ? 'Order refunded'
                : 'Order cancelled',
            body: `A ${moduleLabel} order is now ${statusLabel}.`,
            module: client_1.NotificationModule.ORDERS,
            type: client_1.NotificationType.ORDER,
            route: '/pro/admin/orders',
            dedupeKey: `order-status:${params.orderId}:${params.status}`,
            metadata: {
                orderId: params.orderId,
                moduleType: params.moduleType,
                status: params.status,
                userId: params.userId,
                source: 'pro_status_flow',
            },
        });
    }
}
function allowedProviderOrderTransitions(moduleType, currentStatus) {
    const isServiceFlow = moduleType === client_1.ModuleType.HOME_SERVICES || moduleType === client_1.ModuleType.HOUSE_HELP;
    if (isServiceFlow) {
        switch (currentStatus) {
            case client_1.OrderStatus.PENDING:
                return [client_1.OrderStatus.CONFIRMED];
            case client_1.OrderStatus.CONFIRMED:
                return [client_1.OrderStatus.DISPATCHED, client_1.OrderStatus.IN_PROGRESS];
            case client_1.OrderStatus.DISPATCHED:
                return [client_1.OrderStatus.IN_PROGRESS, client_1.OrderStatus.COMPLETED];
            case client_1.OrderStatus.IN_PROGRESS:
                return [client_1.OrderStatus.COMPLETED];
            case client_1.OrderStatus.PROCESSING:
                return [client_1.OrderStatus.DISPATCHED, client_1.OrderStatus.IN_PROGRESS, client_1.OrderStatus.COMPLETED];
            default:
                return [];
        }
    }
    switch (currentStatus) {
        case client_1.OrderStatus.PENDING:
            return [client_1.OrderStatus.CONFIRMED];
        case client_1.OrderStatus.CONFIRMED:
            return [client_1.OrderStatus.PROCESSING];
        case client_1.OrderStatus.PROCESSING:
            return [client_1.OrderStatus.DISPATCHED];
        case client_1.OrderStatus.DISPATCHED:
            return [client_1.OrderStatus.IN_PROGRESS];
        case client_1.OrderStatus.IN_PROGRESS:
            return [client_1.OrderStatus.COMPLETED];
        default:
            return [];
    }
}
async function notifyRideLifecycle(params) {
    const statusLabel = formatModule(params.status);
    const title = params.event === 'claimed' ? 'Driver assigned' : 'Ride status update';
    const body = params.event === 'claimed'
        ? `Your driver is assigned${params.pickupLabel ? ` and heading to ${params.pickupLabel}` : ''}.`
        : `Your ride is now ${statusLabel}.`;
    try {
        await (0, notifications_1.createBackendNotification)({
            userId: params.userId,
            type: client_1.NotificationType.RIDE,
            module: client_1.NotificationModule.RIDE,
            title,
            body,
            route: `/ride/tracking/${params.rideId}`,
            dedupeKey: `pro-ride:${params.rideId}:${params.status}:${params.event}`,
            metadata: {
                rideId: params.rideId,
                status: params.status,
                source: 'pro_status_flow',
            },
        });
    }
    catch (error) {
        console.error('[PRO NOTIFY] Failed to send ride lifecycle notification', {
            rideId: params.rideId,
            status: params.status,
            event: params.event,
            error: error instanceof Error ? error.message : String(error),
        });
    }
    if (params.status === client_1.RideStatus.CANCELLED) {
        await (0, notifications_1.notifySuperAdmins)({
            title: 'Ride cancelled',
            body: `A ride is now ${statusLabel}.`,
            module: client_1.NotificationModule.RIDE,
            type: client_1.NotificationType.RIDE,
            route: '/pro/admin/rides',
            dedupeKey: `ride-status:${params.rideId}:${params.status}`,
            metadata: {
                rideId: params.rideId,
                status: params.status,
                userId: params.userId,
                source: 'pro_status_flow',
            },
        });
    }
}
async function notifyAppointmentLifecycle(params) {
    const statusLabel = formatModule(params.status);
    try {
        await (0, notifications_1.createBackendNotification)({
            userId: params.userId,
            type: client_1.NotificationType.APPOINTMENT,
            module: client_1.NotificationModule.DOCTOR,
            title: 'Appointment status update',
            body: `Your appointment is now ${statusLabel}.`,
            route: '/doctor/appointments',
            dedupeKey: `pro-appointment:${params.appointmentId}:${params.status}`,
            metadata: {
                appointmentId: params.appointmentId,
                doctorId: params.doctorId,
                status: params.status,
                source: 'pro_status_flow',
            },
        });
    }
    catch (error) {
        console.error('[PRO NOTIFY] Failed to send appointment notification', {
            appointmentId: params.appointmentId,
            status: params.status,
            error: error instanceof Error ? error.message : String(error),
        });
    }
    if (params.status === client_1.AppointmentStatus.CANCELLED ||
        params.status === client_1.AppointmentStatus.REJECTED) {
        await (0, notifications_1.notifySuperAdmins)({
            title: params.status === client_1.AppointmentStatus.REJECTED
                ? 'Appointment rejected'
                : 'Appointment cancelled',
            body: `An appointment is now ${statusLabel}.`,
            module: client_1.NotificationModule.DOCTOR,
            type: client_1.NotificationType.APPOINTMENT,
            route: '/pro/admin/appointments',
            dedupeKey: `appointment-status:${params.appointmentId}:${params.status}`,
            metadata: {
                appointmentId: params.appointmentId,
                doctorId: params.doctorId,
                status: params.status,
                userId: params.userId,
                source: 'pro_status_flow',
            },
        });
    }
}
function isPresent(value) {
    return value != null;
}
function normalizeText(value) {
    return value
        .toLowerCase()
        .replace(/[^a-z0-9\s]/g, ' ')
        .replace(/\s+/g, ' ')
        .trim();
}
function slugifyStoreName(value) {
    return value
        .trim()
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '-')
        .replace(/^-+|-+$/g, '');
}
async function ensureUniqueSlug(baseValue, exists) {
    const baseSlug = slugifyStoreName(baseValue) || 'item';
    let slug = baseSlug;
    let suffix = 1;
    while (await exists(slug)) {
        suffix += 1;
        slug = `${baseSlug}-${suffix}`;
    }
    return slug;
}
const RESTAURANT_REDEEM_CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
function generateRestaurantRedeemCode() {
    let code = '';
    for (let index = 0; index < 8; index += 1) {
        code += RESTAURANT_REDEEM_CODE_ALPHABET[(0, crypto_1.randomInt)(RESTAURANT_REDEEM_CODE_ALPHABET.length)];
    }
    return code;
}
async function nextRestaurantRedeemCode() {
    for (let attempt = 0; attempt < 10; attempt += 1) {
        const candidate = generateRestaurantRedeemCode();
        const existing = await db_1.prisma.restaurant.findUnique({
            where: { redeemCode: candidate },
            select: { id: true },
        });
        if (!existing)
            return candidate;
    }
    throw new Error('Could not generate a unique restaurant redeem code.');
}
function matchesBusinessName(query, candidate) {
    const left = normalizeText(query);
    const right = normalizeText(candidate);
    if (!left || !right)
        return false;
    if (left === right)
        return true;
    if (left.includes(right) || right.includes(left))
        return true;
    const leftTokens = left.split(' ').filter((token) => token.length >= 3);
    if (leftTokens.length === 0)
        return false;
    return leftTokens.every((token) => right.includes(token));
}
function normalizeBindings(value) {
    const map = value != null && typeof value === 'object'
        ? value
        : {};
    const finalStringList = (key) => {
        const raw = map[key];
        if (!Array.isArray(raw))
            return [];
        return raw.map((entry) => entry.toString());
    };
    return {
        shoppingStoreIds: finalStringList('shoppingStoreIds'),
        restaurantIds: finalStringList('restaurantIds'),
        restaurantNames: finalStringList('restaurantNames'),
        pharmacyBusinesses: finalStringList('pharmacyBusinesses'),
        providerIds: finalStringList('providerIds'),
        doctorIds: finalStringList('doctorIds'),
        laundryServiceIds: finalStringList('laundryServiceIds'),
    };
}
function normalizeStringList(value) {
    if (!Array.isArray(value)) {
        return [];
    }
    return Array.from(new Set(value
        .map((entry) => entry?.toString().trim() ?? '')
        .filter((entry) => entry.length > 0)));
}
function mergeStringLists(left, right) {
    return Array.from(new Set([...left, ...right]));
}
async function sanitizeProviderBindingOverrides(activeModules, overrides) {
    const hasServices = activeModules.includes(client_1.ProModule.SERVICES);
    const hasLaundry = activeModules.includes(client_1.ProModule.LAUNDRY);
    const providerIdsRaw = normalizeStringList(overrides.providerIds);
    const laundryServiceIdsRaw = normalizeStringList(overrides.laundryServiceIds);
    const [providers, laundryServices] = await Promise.all([
        !hasServices || providerIdsRaw.length === 0
            ? Promise.resolve([])
            : db_1.prisma.homeServiceProvider.findMany({
                where: { id: { in: providerIdsRaw } },
                select: { id: true },
            }),
        !hasLaundry || laundryServiceIdsRaw.length === 0
            ? Promise.resolve([])
            : db_1.prisma.laundryService.findMany({
                where: { id: { in: laundryServiceIdsRaw } },
                select: { id: true },
            }),
    ]);
    return {
        providerIds: providers.map((provider) => provider.id),
        laundryServiceIds: laundryServices.map((service) => service.id),
    };
}
function normalizeHours(value, defaults) {
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    const result = {};
    for (const key of Object.keys(defaults)) {
        result[key] = map[key]?.toString().trim() || defaults[key];
    }
    return result;
}
function toFiniteNumber(value) {
    if (typeof value === 'number' && Number.isFinite(value))
        return value;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
}
function defaultHouseHelpConfig() {
    return {
        bookingTypes: ['One-time job', 'Daily recurring', 'Weekly recurring'],
        shiftDurations: ['2 hours', '4 hours', '8 hours'],
        homeSizes: ['F2', 'F3', 'F4'],
        arrivalTargets: ['Within 30 min', 'Scheduled slot'],
        supplyModes: ['Provider supplies', 'Customer supplies'],
    };
}
function defaultLaundryServiceBookingConfig(basePrice) {
    const washAndFoldBasePrice = Number.isFinite(basePrice) && basePrice > 0
        ? basePrice
        : 6000;
    return {
        itemCatalog: [
            { id: 'shirts', label: 'Shirt', price: 700, category: 'unit' },
            { id: 't_shirt', label: 'T-Shirt', price: 500, category: 'unit' },
            { id: 'polo', label: 'Polo', price: 500, category: 'unit' },
            { id: 'trouser', label: 'Trouser', price: 800, category: 'unit' },
            { id: 'blazer', label: 'Blazer', price: 1500, category: 'unit' },
            { id: 'suit_2_pieces', label: 'Suit 2 pieces', price: 2000, category: 'unit' },
            { id: 'suit_3_pieces', label: 'Suit 3 pieces', price: 2700, category: 'unit' },
            { id: 'jacket', label: 'Jacket', price: 1500, category: 'unit' },
            { id: 'dress', label: 'Dress', price: 1200, category: 'unit' },
            {
                id: 'wash_fold_10_20',
                label: 'Wash & Fold 10-20 pieces',
                price: washAndFoldBasePrice,
                category: 'group',
                spec: '10 to 20 pieces',
            },
            {
                id: 'wash_fold_21_30',
                label: 'Wash & Fold 21-30 pieces',
                price: 12000,
                category: 'group',
                spec: '21 to 30 pieces',
            },
            {
                id: 'wash_fold_31_40',
                label: 'Wash & Fold 31-40 pieces',
                price: 14500,
                category: 'group',
                spec: '31 to 40 pieces',
            },
        ],
        pickupSlots: ['08:00 - 10:00', '10:00 - 12:00', '14:00 - 16:00', '16:00 - 18:00'],
        turnaroundHours: 26,
        minNoticeHours: 0,
        maxAdvanceDays: 5,
        taxRatePercent: 8,
        deliveryFee: 0,
    };
}
function unconfiguredLaundryServiceBookingConfig(basePrice) {
    const defaults = defaultLaundryServiceBookingConfig(basePrice);
    return {
        ...defaults,
        itemCatalog: [],
    };
}
function normalizeLaundryServiceBookingConfig(value, fallback) {
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    const normalizeItemId = (label, idValue) => {
        const normalizedId = (idValue ?? '')
            .trim()
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, '_')
            .replace(/^_+|_+$/g, '');
        if (normalizedId.length > 0) {
            return normalizedId.slice(0, 40);
        }
        return label
            .trim()
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, '_')
            .replace(/^_+|_+$/g, '')
            .slice(0, 40);
    };
    const itemCatalogRaw = Array.isArray(map.itemCatalog) ? map.itemCatalog : null;
    const hasItemCatalog = itemCatalogRaw != null;
    const itemCatalog = itemCatalogRaw == null
        ? fallback.itemCatalog
        : itemCatalogRaw
            .map((entry) => entry != null && typeof entry === 'object' && !Array.isArray(entry)
            ? entry
            : null)
            .filter((entry) => entry != null)
            .map((entry) => {
            const label = entry.label?.toString().trim() ?? '';
            const price = toFiniteNumber(entry.price) ?? 0;
            const id = normalizeItemId(label, entry.id?.toString());
            const rawCategory = entry.category?.toString().trim().toLowerCase() ?? '';
            const inferCategory = id.includes('wash_fold_') || label.toLowerCase().includes('wash & fold')
                ? 'group'
                : 'unit';
            const category = rawCategory === 'group' || rawCategory === 'unit'
                ? rawCategory
                : inferCategory;
            const specRaw = entry.spec?.toString().trim() ?? '';
            return {
                id,
                label,
                price,
                category,
                spec: category === 'group' && specRaw.length > 0 ? specRaw : null,
            };
        })
            .filter((entry) => entry.id.length > 0 &&
            entry.label.length > 0 &&
            Number.isFinite(entry.price) &&
            entry.price > 0 &&
            (entry.category === 'unit' || entry.category === 'group'))
            .slice(0, 24);
    const pickupSlotsRaw = Array.isArray(map.pickupSlots) ? map.pickupSlots : null;
    const pickupSlots = pickupSlotsRaw == null
        ? fallback.pickupSlots
        : normalizeStringList(pickupSlotsRaw).slice(0, 12);
    const turnaroundHoursRaw = toFiniteNumber(map.turnaroundHours);
    const minNoticeHoursRaw = toFiniteNumber(map.minNoticeHours);
    const maxAdvanceDaysRaw = toFiniteNumber(map.maxAdvanceDays);
    const taxRatePercentRaw = toFiniteNumber(map.taxRatePercent);
    const deliveryFeeRaw = toFiniteNumber(map.deliveryFee);
    return {
        itemCatalog: hasItemCatalog ? itemCatalog : fallback.itemCatalog,
        pickupSlots: pickupSlots.length > 0 ? pickupSlots : fallback.pickupSlots,
        turnaroundHours: turnaroundHoursRaw != null &&
            Number.isInteger(turnaroundHoursRaw) &&
            turnaroundHoursRaw >= 1 &&
            turnaroundHoursRaw <= 168
            ? turnaroundHoursRaw
            : fallback.turnaroundHours,
        minNoticeHours: minNoticeHoursRaw != null &&
            Number.isInteger(minNoticeHoursRaw) &&
            minNoticeHoursRaw >= 0 &&
            minNoticeHoursRaw <= 72
            ? minNoticeHoursRaw
            : fallback.minNoticeHours,
        maxAdvanceDays: maxAdvanceDaysRaw != null &&
            Number.isInteger(maxAdvanceDaysRaw) &&
            maxAdvanceDaysRaw >= 1 &&
            maxAdvanceDaysRaw <= 30
            ? maxAdvanceDaysRaw
            : fallback.maxAdvanceDays,
        taxRatePercent: taxRatePercentRaw != null &&
            Number.isFinite(taxRatePercentRaw) &&
            taxRatePercentRaw >= 0 &&
            taxRatePercentRaw <= 40
            ? Number(taxRatePercentRaw.toFixed(2))
            : fallback.taxRatePercent,
        deliveryFee: deliveryFeeRaw != null &&
            Number.isFinite(deliveryFeeRaw) &&
            deliveryFeeRaw >= 0 &&
            deliveryFeeRaw <= 100000
            ? Number(deliveryFeeRaw.toFixed(2))
            : fallback.deliveryFee,
    };
}
function normalizeServiceZoneConfig(value, fallback) {
    const defaults = fallback ?? {
        enabled: false,
        centerLatitude: null,
        centerLongitude: null,
        radiusKm: 1,
    };
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    const radiusRaw = toFiniteNumber(map.radiusKm ?? defaults.radiusKm);
    const centerLatitude = toFiniteNumber(map.centerLatitude ?? defaults.centerLatitude);
    const centerLongitude = toFiniteNumber(map.centerLongitude ?? defaults.centerLongitude);
    return {
        enabled: map.enabled == null ? defaults.enabled : Boolean(map.enabled),
        centerLatitude: centerLatitude != null && centerLatitude >= -90 && centerLatitude <= 90
            ? centerLatitude
            : defaults.centerLatitude,
        centerLongitude: centerLongitude != null && centerLongitude >= -180 && centerLongitude <= 180
            ? centerLongitude
            : defaults.centerLongitude,
        radiusKm: radiusRaw != null && radiusRaw > 0 && radiusRaw <= 120
            ? radiusRaw
            : defaults.radiusKm,
    };
}
function normalizeHouseHelpConfig(value, fallback) {
    const defaults = fallback ?? defaultHouseHelpConfig();
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    const readList = (key, max = 8) => {
        if (!Array.isArray(map[key]))
            return defaults[key];
        const values = normalizeStringList(map[key]).slice(0, max);
        return values.length === 0 ? defaults[key] : values;
    };
    return {
        bookingTypes: readList('bookingTypes'),
        shiftDurations: readList('shiftDurations'),
        homeSizes: readList('homeSizes'),
        arrivalTargets: readList('arrivalTargets'),
        supplyModes: readList('supplyModes'),
    };
}
function serviceZoneFromAvailabilityJson(value) {
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    const nested = map.serviceZone;
    return normalizeServiceZoneConfig(nested, normalizeServiceZoneConfig(map.serviceZone));
}
function houseHelpConfigFromAvailabilityJson(value) {
    const map = value != null && typeof value === 'object' && !Array.isArray(value)
        ? value
        : {};
    return normalizeHouseHelpConfig(map.houseHelpConfig);
}
function normalizeProviderAvailabilityJson(params) {
    const defaults = {
        weekdays: '08:00 AM - 06:00 PM',
        saturday: '09:00 AM - 02:00 PM',
        sunday: 'Closed',
    };
    const existingHours = normalizeHours(params.current, defaults);
    const updatedHours = params.availability == null
        ? existingHours
        : normalizeHours(params.availability, defaults);
    const existingServiceZone = serviceZoneFromAvailabilityJson(params.current);
    const existingHouseHelpConfig = houseHelpConfigFromAvailabilityJson(params.current);
    return {
        ...updatedHours,
        serviceZone: params.serviceZone == null
            ? existingServiceZone
            : normalizeServiceZoneConfig(params.serviceZone, existingServiceZone),
        houseHelpConfig: params.houseHelpConfig == null
            ? existingHouseHelpConfig
            : normalizeHouseHelpConfig(params.houseHelpConfig, existingHouseHelpConfig),
    };
}
function toRadians(value) {
    return (value * Math.PI) / 180;
}
function haversineDistanceKm(startLatitude, startLongitude, endLatitude, endLongitude) {
    const earthRadiusKm = 6371;
    const latitudeDelta = toRadians(endLatitude - startLatitude);
    const longitudeDelta = toRadians(endLongitude - startLongitude);
    const startLatRad = toRadians(startLatitude);
    const endLatRad = toRadians(endLatitude);
    const a = Math.sin(latitudeDelta / 2) * Math.sin(latitudeDelta / 2) +
        Math.cos(startLatRad) *
            Math.cos(endLatRad) *
            Math.sin(longitudeDelta / 2) *
            Math.sin(longitudeDelta / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return earthRadiusKm * c;
}
function effectiveServiceZoneRadiusKm(zoneRadiusKm, moduleType) {
    if (moduleType === client_1.ModuleType.HOUSE_HELP) {
        return Math.min(zoneRadiusKm, HOUSE_HELP_MAX_MATCH_RADIUS_KM);
    }
    return zoneRadiusKm;
}
function isHouseHelpCategorySlug(value) {
    const normalized = (value ?? '').toLowerCase().trim();
    return (normalized === 'house-help' ||
        normalized === 'house_help' ||
        normalized === 'househelp' ||
        normalized === 'maid');
}
function capServiceZoneRadiusForHouseHelp(value) {
    if (value == null || typeof value !== 'object' || Array.isArray(value)) {
        return value;
    }
    const map = { ...value };
    const radiusRaw = toFiniteNumber(map.radiusKm);
    const normalizedRadius = radiusRaw == null
        ? HOUSE_HELP_MAX_MATCH_RADIUS_KM
        : Math.max(0.1, Math.min(radiusRaw, HOUSE_HELP_MAX_MATCH_RADIUS_KM));
    map.radiusKm = normalizedRadius;
    return map;
}
function orderServiceLocation(order) {
    const firstItemMetadata = order.items[0]?.metadata &&
        typeof order.items[0].metadata === 'object' &&
        !Array.isArray(order.items[0].metadata)
        ? order.items[0].metadata
        : null;
    const serviceLocation = firstItemMetadata?.serviceLocation &&
        typeof firstItemMetadata.serviceLocation === 'object' &&
        !Array.isArray(firstItemMetadata.serviceLocation)
        ? firstItemMetadata.serviceLocation
        : null;
    const latitude = toFiniteNumber(serviceLocation?.latitude ?? order.address?.latitude);
    const longitude = toFiniteNumber(serviceLocation?.longitude ?? order.address?.longitude);
    if (latitude == null || longitude == null)
        return null;
    return { latitude, longitude };
}
function assignedProviderIdFromMetadata(metadata) {
    if (metadata == null || typeof metadata !== 'object' || Array.isArray(metadata)) {
        return null;
    }
    const map = metadata;
    const assigned = map.assignedProviderId?.toString().trim();
    if (assigned && assigned.length > 0)
        return assigned;
    const providerId = map.providerId?.toString().trim();
    return providerId && providerId.length > 0 ? providerId : null;
}
function firstImageUrlFromJson(value) {
    if (!Array.isArray(value))
        return null;
    const url = value
        .map((entry) => entry?.toString().trim() ?? '')
        .find((entry) => entry.length > 0);
    return url ?? null;
}
function normalizeComparableText(value) {
    return value.trim().toLowerCase();
}
function readMetadataMap(value) {
    if (value == null || typeof value !== 'object' || Array.isArray(value)) {
        return null;
    }
    return value;
}
function pharmacyBusinessFromOrderItem(item) {
    const productMetadata = readMetadataMap(item.product?.metadata);
    const itemMetadata = readMetadataMap(item.metadata);
    const candidates = [
        item.medicine?.pharmacy?.name,
        productMetadata?.sourceBusiness,
        itemMetadata?.sourceBusiness,
        itemMetadata?.selectedPharmacy,
        itemMetadata?.shopName,
        item.brand,
    ];
    for (const entry of candidates) {
        const value = entry?.toString().trim();
        if (value != null && value.length > 0) {
            return value;
        }
    }
    return null;
}
function isBoundPharmacyBusiness(businesses, sourceBusiness) {
    if (sourceBusiness == null || sourceBusiness.trim().length == 0) {
        return false;
    }
    const normalized = normalizeComparableText(sourceBusiness);
    return businesses.some((value) => normalizeComparableText(value) === normalized);
}
function pharmacyOrderMatchesBindings(bindings, items) {
    if (bindings.pharmacyBusinesses.length === 0) {
        return false;
    }
    return items.some((item) => isBoundPharmacyBusiness(bindings.pharmacyBusinesses, pharmacyBusinessFromOrderItem(item)));
}
function hasShopOrderAccess(bindings, order) {
    switch (order.moduleType) {
        case client_1.ModuleType.SHOPPING:
            return (bindings.shoppingStoreIds.length > 0 &&
                order.items.some((item) => item.product?.shopId != null
                    ? bindings.shoppingStoreIds.includes(item.product.shopId)
                    : false));
        case client_1.ModuleType.FOOD:
            return (bindings.restaurantNames.length > 0 &&
                order.items.some((item) => item.brand != null ? bindings.restaurantNames.includes(item.brand) : false));
        case client_1.ModuleType.PHARMACY:
            return pharmacyOrderMatchesBindings(bindings, order.items);
        default:
            return false;
    }
}
function hasProviderOrderAccess(bindings, order) {
    switch (order.moduleType) {
        case client_1.ModuleType.HOME_SERVICES:
        case client_1.ModuleType.HOUSE_HELP:
            return (bindings.providerIds.length > 0 &&
                order.items.some((item) => item.externalRefId != null
                    ? bindings.providerIds.includes(item.externalRefId)
                    : (() => {
                        const assignedProviderId = assignedProviderIdFromMetadata(item.metadata);
                        return (assignedProviderId != null &&
                            bindings.providerIds.includes(assignedProviderId));
                    })()));
        case client_1.ModuleType.LAUNDRY:
            return (bindings.laundryServiceIds.length > 0 &&
                order.items.some((item) => item.externalRefId != null
                    ? bindings.laundryServiceIds.includes(item.externalRefId)
                    : false));
        default:
            return false;
    }
}
function customerName(user) {
    return `${user.firstName} ${user.lastName}`.trim();
}
function orderAddressLabel(order, firstItemMetadata) {
    const metadata = order.metadata && typeof order.metadata === 'object' && !Array.isArray(order.metadata)
        ? order.metadata
        : null;
    const itemMetadata = firstItemMetadata &&
        typeof firstItemMetadata === 'object' &&
        !Array.isArray(firstItemMetadata)
        ? firstItemMetadata
        : null;
    return (itemMetadata?.address?.toString() ??
        metadata?.address?.toString() ??
        order.address?.line1 ??
        '');
}
function queueSourceLabel(moduleType, firstItem) {
    const itemMetadata = firstItem?.metadata &&
        typeof firstItem.metadata === 'object' &&
        !Array.isArray(firstItem.metadata)
        ? firstItem.metadata
        : null;
    return (itemMetadata?.shopName?.toString() ??
        itemMetadata?.sourceBusiness?.toString() ??
        firstItem?.brand ??
        firstItem?.name ??
        formatModule(moduleType));
}
function queueModuleForOrder(moduleType) {
    switch (moduleType) {
        case client_1.ModuleType.HOME_SERVICES:
        case client_1.ModuleType.HOUSE_HELP:
            return 'services';
        default:
            return moduleType.toLowerCase();
    }
}
function serializeQueueOrderItem(order, options) {
    const totalItems = order.items.reduce((sum, item) => sum + item.quantity, 0);
    const firstItem = order.items[0];
    const firstItemMetadata = firstItem?.metadata &&
        typeof firstItem.metadata === 'object' &&
        !Array.isArray(firstItem.metadata)
        ? firstItem.metadata
        : null;
    const providerId = options?.providerIdOverride ??
        (order.moduleType === client_1.ModuleType.HOME_SERVICES ||
            order.moduleType === client_1.ModuleType.HOUSE_HELP
            ? (firstItem?.externalRefId ??
                assignedProviderIdFromMetadata(firstItemMetadata) ??
                null)
            : null);
    const queueType = options?.queueType ??
        (providerId == null || providerId.trim().length === 0
            ? 'open'
            : 'assigned');
    const categorySlug = firstItemMetadata?.categorySlug?.toString() ?? null;
    const prescriptionRequest = firstItemMetadata?.prescriptionRequest == true ||
        firstItem?.name?.toLowerCase().includes('prescription') == true;
    const prescriptionImageUrl = firstItemMetadata?.prescriptionImageUrl?.toString().trim() ?? '';
    const prescriptionPharmacy = firstItemMetadata?.selectedPharmacy?.toString().trim() ||
        firstItemMetadata?.sourceBusiness?.toString().trim() ||
        '';
    const prescriptionNote = firstItemMetadata?.prescriptionNote?.toString().trim() ?? '';
    // Marketplace source link (e.g. AliExpress) captured at checkout so the
    // operator can reorder the item without searching for it again.
    const aliexpressProductUrl = firstItemMetadata?.productUrl?.toString().trim() ?? '';
    return {
        id: order.id,
        module: queueModuleForOrder(order.moduleType),
        moduleType: order.moduleType,
        status: order.status,
        title: `${formatModule(order.moduleType)} #${order.id.slice(-5)}`,
        subtitle: `${totalItems} item${totalItems == 1 ? '' : 's'} • ${queueSourceLabel(order.moduleType, firstItem)}`,
        amount: formatCurrency(typeof order.total === 'number'
            ? order.total
            : Number(order.total.toString())),
        customerName: customerName(order.user),
        customerPhone: order.user.phone,
        notes: order.notes,
        address: orderAddressLabel(order, firstItem?.metadata),
        createdAt: order.createdAt,
        customerUserId: order.userId,
        providerId,
        categorySlug,
        aliexpressProductUrl: aliexpressProductUrl.length > 0 ? aliexpressProductUrl : null,
        prescriptionRequest,
        prescription: prescriptionRequest ||
            prescriptionImageUrl.length > 0 ||
            prescriptionPharmacy.length > 0 ||
            prescriptionNote.length > 0
            ? {
                imageUrl: prescriptionImageUrl.length > 0 ? prescriptionImageUrl : null,
                pharmacy: prescriptionPharmacy.length > 0 ? prescriptionPharmacy : null,
                note: prescriptionNote.length > 0 ? prescriptionNote : null,
            }
            : null,
        queueType,
        distanceKm: options?.distanceKm != null
            ? Number(options.distanceKm.toFixed(1))
            : null,
    };
}
function serializeQueueAppointmentItem(appointment) {
    return {
        id: appointment.id,
        module: 'doctor',
        status: appointment.status,
        title: customerName(appointment.user),
        subtitle: `${appointment.timeSlot} • ${appointment.appointmentType}`,
        doctorName: appointment.doctor.name,
        customerPhone: appointment.user.phone,
        notes: appointment.notes,
        appointmentAt: appointment.appointmentAt,
        customerUserId: appointment.userId,
    };
}
function serializeDispatchQueueOrderItem(order, currentUserId) {
    const totalItems = order.items.reduce((sum, item) => sum + item.quantity, 0);
    const firstItem = order.items[0];
    return {
        id: order.id,
        module: order.moduleType.toLowerCase(),
        status: order.status,
        title: `${formatModule(order.moduleType)} #${order.id.slice(-5)}`,
        subtitle: `${totalItems} item${totalItems == 1 ? '' : 's'} • ${queueSourceLabel(order.moduleType, firstItem)}`,
        amount: formatCurrency(typeof order.total === 'number'
            ? order.total
            : Number(order.total.toString())),
        customerName: customerName(order.user),
        customerPhone: order.user.phone,
        notes: order.notes,
        address: orderAddressLabel(order, firstItem?.metadata),
        queueType: order.deliveryUserId == currentUserId ? 'assigned' : 'open',
        createdAt: order.createdAt,
        customerUserId: order.userId,
    };
}
function serializeRideQueueItem(ride, currentUserId) {
    const fare = ride.estimatedFare == null
        ? ''
        : formatCurrency(typeof ride.estimatedFare === 'number'
            ? ride.estimatedFare
            : Number(ride.estimatedFare.toString()));
    return {
        id: ride.id,
        module: 'ride',
        status: ride.status,
        title: `${ride.rideCategory.name} Ride`,
        subtitle: `${ride.pickupLabel ?? 'Pickup pending'} -> ${ride.dropoffLabel ?? 'Dropoff pending'}`,
        amount: fare,
        pickup: ride.pickupLabel,
        destination: ride.dropoffLabel,
        eta: ride.etaLabel,
        customerName: customerName(ride.user),
        customerPhone: ride.user.phone,
        queueType: ride.driverUserId == currentUserId ? 'assigned' : 'open',
        createdAt: ride.createdAt,
        customerUserId: ride.userId,
    };
}
async function resolveBindings(businessName, activeModules) {
    const bindings = {
        shoppingStoreIds: [],
        restaurantIds: [],
        restaurantNames: [],
        pharmacyBusinesses: [],
        providerIds: [],
        doctorIds: [],
        laundryServiceIds: [],
    };
    const needsShopping = activeModules.includes(client_1.ProModule.SHOPPING) ||
        activeModules.includes(client_1.ProModule.PHARMACY);
    const needsFood = activeModules.includes(client_1.ProModule.FOOD);
    const needsDoctor = activeModules.includes(client_1.ProModule.DOCTOR);
    const needsServices = activeModules.includes(client_1.ProModule.SERVICES);
    const needsLaundry = activeModules.includes(client_1.ProModule.LAUNDRY);
    const [stores, restaurants, doctors, providers, pharmacyProducts, laundryServices] = await Promise.all([
        needsShopping
            ? db_1.prisma.shoppingStore.findMany({
                select: { id: true, name: true },
            })
            : Promise.resolve([]),
        needsFood
            ? db_1.prisma.restaurant.findMany({
                select: { id: true, name: true },
            })
            : Promise.resolve([]),
        needsDoctor
            ? db_1.prisma.doctor.findMany({
                select: { id: true, name: true },
            })
            : Promise.resolve([]),
        needsServices
            ? db_1.prisma.homeServiceProvider.findMany({
                select: { id: true, name: true },
            })
            : Promise.resolve([]),
        activeModules.includes(client_1.ProModule.PHARMACY)
            ? db_1.prisma.pharmacy.findMany({
                select: { name: true },
            })
            : Promise.resolve([]),
        needsLaundry
            ? db_1.prisma.laundryService.findMany({
                select: { id: true, name: true },
            })
            : Promise.resolve([]),
    ]);
    bindings.shoppingStoreIds = stores
        .filter((store) => matchesBusinessName(businessName, store.name))
        .map((store) => store.id);
    const matchedRestaurants = restaurants.filter((restaurant) => matchesBusinessName(businessName, restaurant.name));
    bindings.restaurantIds = matchedRestaurants.map((restaurant) => restaurant.id);
    bindings.restaurantNames = matchedRestaurants.map((restaurant) => restaurant.name);
    bindings.doctorIds = doctors
        .filter((doctor) => matchesBusinessName(businessName, doctor.name))
        .map((doctor) => doctor.id);
    bindings.providerIds = providers
        .filter((provider) => matchesBusinessName(businessName, provider.name))
        .map((provider) => provider.id);
    bindings.laundryServiceIds = laundryServices
        .filter((service) => matchesBusinessName(businessName, service.name))
        .map((service) => service.id);
    // Pharmacies are first-class rows now; bind by pharmacy name match.
    bindings.pharmacyBusinesses = pharmacyProducts
        .filter((pharmacy) => matchesBusinessName(businessName, pharmacy.name))
        .map((pharmacy) => pharmacy.name);
    return bindings;
}
function normalizeResolvedBindingsForProfileType(type, bindings) {
    if (type !== client_1.ProProfileType.PROVIDER) {
        return bindings;
    }
    return {
        ...bindings,
        providerIds: [],
        laundryServiceIds: [],
    };
}
async function syncLaundryOwnership(userId, type, activeModules, bindings, db = db_1.prisma) {
    const ownsLaundry = type === client_1.ProProfileType.PROVIDER &&
        activeModules.includes(client_1.ProModule.LAUNDRY);
    if (!ownsLaundry) {
        await db.laundryService.updateMany({
            where: { providerUserId: userId },
            data: { providerUserId: null },
        });
        return [];
    }
    await db.laundryService.updateMany({
        where: {
            providerUserId: userId,
            ...(bindings.laundryServiceIds.length === 0
                ? {}
                : { id: { notIn: bindings.laundryServiceIds } }),
        },
        data: { providerUserId: null },
    });
    if (bindings.laundryServiceIds.length > 0) {
        await db.laundryService.updateMany({
            where: {
                id: { in: bindings.laundryServiceIds },
                OR: [{ providerUserId: null }, { providerUserId: userId }],
            },
            data: { providerUserId: userId },
        });
    }
    const ownedServices = await db.laundryService.findMany({
        where: { providerUserId: userId },
        select: { id: true },
    });
    return ownedServices.map((service) => service.id);
}
async function hydrateProfileBindingsIfMissing(profile) {
    const bindings = normalizeBindings(profile.bindings);
    const hasBindings = bindings.shoppingStoreIds.length > 0 ||
        bindings.restaurantIds.length > 0 ||
        bindings.restaurantNames.length > 0 ||
        bindings.pharmacyBusinesses.length > 0 ||
        bindings.providerIds.length > 0 ||
        bindings.doctorIds.length > 0 ||
        bindings.laundryServiceIds.length > 0;
    if (hasBindings) {
        return profile;
    }
    const resolvedBindingsRaw = await resolveBindings(profile.businessName, profile.activeModules);
    const resolvedBindings = normalizeResolvedBindingsForProfileType(profile.type, resolvedBindingsRaw);
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, resolvedBindings);
    return db_1.prisma.proProfile.update({
        where: { id: profile.id },
        data: {
            bindings: {
                ...resolvedBindings,
                laundryServiceIds: ownedLaundryServiceIds,
            },
        },
    });
}
function emptyShopSummary(module, title, actionLabel, businessName) {
    return {
        module,
        title,
        subtitle: businessName != null && businessName.trim().length > 0
            ? `No matching business is currently bound for "${businessName}". Update the pro profile business name to match the real store, restaurant, or pharmacy listing.`
            : 'No business is currently bound to this module yet.',
        metrics: [
            '0 active business units',
            '0 pending orders',
            '0 published items',
            '0 completed today',
        ],
        recentItems: [],
        actionLabel,
    };
}
function deliveryModuleTypeForProfileModule(module) {
    switch (module) {
        case client_1.ProModule.SHOPPING_DELIVERY:
            return client_1.ModuleType.SHOPPING;
        case client_1.ProModule.FOOD_DELIVERY:
            return client_1.ModuleType.FOOD;
        case client_1.ProModule.PHARMACY_DELIVERY:
            return client_1.ModuleType.PHARMACY;
        default:
            return null;
    }
}
function highlightFromItem(item, module, ctaLabel) {
    if (item == null)
        return null;
    return {
        requestId: item.id,
        module,
        title: item.title,
        amount: item.amount,
        lines: [item.subtitle, item.status, item.meta ?? ''],
        ctaLabel,
    };
}
function orderRecentItems(orders, label) {
    return orders.map((order) => {
        const itemCount = order.items.reduce((sum, item) => sum + item.quantity, 0);
        const firstItem = order.items[0];
        const amount = typeof order.total === 'number'
            ? order.total
            : Number(order.total?.toString?.() ?? 0);
        return {
            id: order.id,
            title: `${label} #${order.id.slice(-5)}`,
            subtitle: `${itemCount} item${itemCount == 1 ? '' : 's'} • ${firstItem?.brand ?? firstItem?.name ?? label}`,
            status: order.status,
            amount: formatCurrency(amount),
            meta: order.createdAt.toISOString(),
        };
    });
}
async function buildShoppingSummary(todayStart, bindings, businessName) {
    if (bindings.shoppingStoreIds.length === 0) {
        return emptyShopSummary('shopping', 'Shopping Store', 'Review Store Binding', businessName);
    }
    const orderWhere = {
        moduleType: client_1.ModuleType.SHOPPING,
        items: {
            some: {
                product: {
                    shopId: { in: bindings.shoppingStoreIds },
                },
            },
        },
    };
    const [productCount, outOfStockCount, pendingOrders, completedToday, recent] = await Promise.all([
        db_1.prisma.product.count({
            where: {
                moduleType: client_1.ModuleType.SHOPPING,
                shopId: { in: bindings.shoppingStoreIds },
            },
        }),
        db_1.prisma.product.count({
            where: {
                moduleType: client_1.ModuleType.SHOPPING,
                inStock: false,
                shopId: { in: bindings.shoppingStoreIds },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: { in: liveOrderStatuses },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: client_1.OrderStatus.COMPLETED,
                updatedAt: { gte: todayStart },
            },
        }),
        db_1.prisma.order.findMany({
            where: orderWhere,
            include: { items: true },
            orderBy: { createdAt: 'desc' },
            take: 3,
        }),
    ]);
    return {
        module: 'shopping',
        title: 'Shopping Store',
        subtitle: 'Live shopping catalog and order activity for your bound stores.',
        metrics: [
            `${productCount} shopping items live`,
            `${pendingOrders} pending shopping orders`,
            `${outOfStockCount} items out of stock`,
            `${completedToday} orders completed today`,
        ],
        recentItems: orderRecentItems(recent, 'Order'),
        actionLabel: 'Review Stock',
    };
}
async function buildFoodSummary(todayStart, bindings, businessName) {
    if (bindings.restaurantIds.length === 0 || bindings.restaurantNames.length === 0) {
        return emptyShopSummary('food', 'Food Store', 'Review Restaurant Binding', businessName);
    }
    const orderWhere = {
        moduleType: client_1.ModuleType.FOOD,
        items: {
            some: {
                brand: { in: bindings.restaurantNames },
            },
        },
    };
    const [restaurantCount, menuCount, pendingOrders, completedToday, recent] = await Promise.all([
        db_1.prisma.restaurant.count({
            where: {
                isOpen: true,
                id: { in: bindings.restaurantIds },
            },
        }),
        db_1.prisma.restaurantMenuItem.count({
            where: {
                isAvailable: true,
                restaurantId: { in: bindings.restaurantIds },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: { in: liveOrderStatuses },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: client_1.OrderStatus.COMPLETED,
                updatedAt: { gte: todayStart },
            },
        }),
        db_1.prisma.order.findMany({
            where: orderWhere,
            include: { items: true },
            orderBy: { createdAt: 'desc' },
            take: 3,
        }),
    ]);
    return {
        module: 'food',
        title: 'Food Store',
        subtitle: 'Restaurant orders and menu operations for your bound restaurants.',
        metrics: [
            `${restaurantCount} open restaurants`,
            `${menuCount} available dishes`,
            `${pendingOrders} food orders in progress`,
            `${completedToday} food orders completed today`,
        ],
        recentItems: orderRecentItems(recent, 'Food'),
        actionLabel: 'Open Kitchen Queue',
    };
}
async function buildPharmacySummary(todayStart, bindings, businessName) {
    if (bindings.pharmacyBusinesses.length === 0) {
        return emptyShopSummary('pharmacy', 'Pharmacy Store', 'Review Pharmacy Binding', businessName);
    }
    const filteredProducts = await db_1.prisma.medicine.findMany({
        where: { pharmacy: { name: { in: bindings.pharmacyBusinesses } } },
        select: {
            id: true,
            requiresPrescription: true,
            inStock: true,
        },
    });
    const pharmacyOrderCandidates = await db_1.prisma.order.findMany({
        where: { moduleType: client_1.ModuleType.PHARMACY },
        select: {
            id: true,
            status: true,
            total: true,
            createdAt: true,
            updatedAt: true,
            items: {
                select: {
                    name: true,
                    brand: true,
                    quantity: true,
                    metadata: true,
                    product: {
                        select: { metadata: true },
                    },
                    medicine: {
                        select: {
                            pharmacy: {
                                select: { name: true },
                            },
                        },
                    },
                },
            },
        },
        orderBy: { createdAt: 'desc' },
        take: 300,
    });
    const pharmacyOrders = pharmacyOrderCandidates.filter((order) => pharmacyOrderMatchesBindings(bindings, order.items));
    const pendingOrders = pharmacyOrders.filter((order) => liveOrderStatuses.includes(order.status)).length;
    const completedToday = pharmacyOrders.filter((order) => order.status === client_1.OrderStatus.COMPLETED && order.updatedAt >= todayStart).length;
    const recent = pharmacyOrders.slice(0, 3);
    const medicineCount = filteredProducts.length;
    const prescriptionItems = filteredProducts.filter((product) => product.requiresPrescription).length;
    return {
        module: 'pharmacy',
        title: 'Pharmacy Store',
        subtitle: 'Medicine catalog and pharmacy order activity for your bound pharmacies.',
        metrics: [
            `${medicineCount} medicines listed`,
            `${prescriptionItems} prescription-only items`,
            `${pendingOrders} pharmacy orders in progress`,
            `${completedToday} pharmacy orders completed today`,
        ],
        recentItems: orderRecentItems(recent, 'Pharmacy'),
        actionLabel: 'Review Orders',
    };
}
async function buildServicesSummary(todayStart, bindings) {
    const [providers, serviceCandidates] = await Promise.all([
        bindings.providerIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.homeServiceProvider.findMany({
                where: { id: { in: bindings.providerIds } },
                select: {
                    id: true,
                    isAvailable: true,
                    availabilityJson: true,
                    category: {
                        select: { slug: true },
                    },
                },
            }),
        bindings.providerIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: { in: [client_1.ModuleType.HOME_SERVICES, client_1.ModuleType.HOUSE_HELP] },
                },
                select: {
                    id: true,
                    moduleType: true,
                    status: true,
                    total: true,
                    createdAt: true,
                    updatedAt: true,
                    address: {
                        select: {
                            latitude: true,
                            longitude: true,
                        },
                    },
                    items: {
                        select: {
                            name: true,
                            quantity: true,
                            brand: true,
                            externalRefId: true,
                            metadata: true,
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 200,
            }),
    ]);
    const providerCount = providers.length;
    const availableCount = providers.filter((provider) => provider.isAvailable).length;
    const pickZoneProvider = (order) => {
        if (order.moduleType === client_1.ModuleType.HOUSE_HELP &&
            !providers.some((provider) => isHouseHelpCategorySlug(provider.category?.slug))) {
            return null;
        }
        const location = orderServiceLocation(order);
        if (location == null)
            return null;
        const matches = providers
            .filter((provider) => {
            if (!provider.isAvailable)
                return false;
            if (order.moduleType === client_1.ModuleType.HOUSE_HELP) {
                return isHouseHelpCategorySlug(provider.category?.slug);
            }
            return true;
        })
            .map((provider) => {
            const zone = serviceZoneFromAvailabilityJson(provider.availabilityJson);
            if (!zone.enabled ||
                zone.centerLatitude == null ||
                zone.centerLongitude == null) {
                return null;
            }
            const distanceKm = haversineDistanceKm(zone.centerLatitude, zone.centerLongitude, location.latitude, location.longitude);
            if (distanceKm >
                effectiveServiceZoneRadiusKm(zone.radiusKm, order.moduleType)) {
                return null;
            }
            return { providerId: provider.id, distanceKm };
        })
            .filter((entry) => entry != null);
        matches.sort((left, right) => left.distanceKm - right.distanceKm);
        return matches.length === 0 ? null : matches[0];
    };
    const relevantOrders = serviceCandidates.filter((order) => {
        const firstItem = order.items[0];
        const directProviderId = firstItem?.externalRefId;
        const assignedProviderId = assignedProviderIdFromMetadata(firstItem?.metadata);
        const providerCanReceiveOrder = (providerId) => {
            if (providerId == null || !bindings.providerIds.includes(providerId)) {
                return false;
            }
            const provider = providers.find((entry) => entry.id === providerId);
            if (provider == null)
                return false;
            if (order.moduleType === client_1.ModuleType.HOUSE_HELP) {
                return isHouseHelpCategorySlug(provider.category?.slug);
            }
            return true;
        };
        if (order.moduleType === client_1.ModuleType.HOME_SERVICES) {
            return providerCanReceiveOrder(directProviderId);
        }
        if (providerCanReceiveOrder(directProviderId)) {
            return true;
        }
        if (providerCanReceiveOrder(assignedProviderId)) {
            return true;
        }
        if (order.status !== client_1.OrderStatus.PENDING)
            return false;
        const zoneCandidate = pickZoneProvider(order);
        return zoneCandidate != null;
    });
    const pendingOrders = relevantOrders.filter((order) => liveOrderStatuses.includes(order.status)).length;
    const completedToday = relevantOrders.filter((order) => order.status === client_1.OrderStatus.COMPLETED && order.updatedAt >= todayStart).length;
    const recent = [...relevantOrders]
        .sort((left, right) => right.createdAt.getTime() - left.createdAt.getTime())
        .slice(0, 3);
    return {
        module: 'services',
        title: 'Home Services',
        subtitle: bindings.providerIds.length === 0
            ? 'No provider bindings were found for this profile. Update the business name to match your provider listing.'
            : 'Service bookings and provider operations for bound providers.',
        metrics: [
            `${providerCount} service providers on platform`,
            `${availableCount} providers available now`,
            `${pendingOrders} active service bookings`,
            `${completedToday} bookings completed today`,
        ],
        recentItems: orderRecentItems(recent, 'Service'),
        actionLabel: 'Start Job',
    };
}
async function buildLaundrySummary(todayStart, bindings) {
    const orderWhere = {
        moduleType: client_1.ModuleType.LAUNDRY,
        items: {
            some: {
                externalRefId: { in: bindings.laundryServiceIds },
            },
        },
    };
    const [serviceCount, activeOrders, completedToday, recent] = await Promise.all([
        db_1.prisma.laundryService.count({
            where: {
                active: true,
                id: { in: bindings.laundryServiceIds },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: { in: liveOrderStatuses },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...orderWhere,
                status: client_1.OrderStatus.COMPLETED,
                updatedAt: { gte: todayStart },
            },
        }),
        db_1.prisma.order.findMany({
            where: orderWhere,
            include: { items: true },
            orderBy: { createdAt: 'desc' },
            take: 3,
        }),
    ]);
    return {
        module: 'laundry',
        title: 'Laundry',
        subtitle: bindings.laundryServiceIds.length === 0
            ? 'No laundry bindings were found for this profile. Update the business name to match your laundry listing.'
            : 'Laundry pickup, cleaning, and delivery flow for owned laundry services.',
        metrics: [
            `${serviceCount} laundry services available`,
            `${activeOrders} active laundry orders`,
            `${completedToday} laundry orders completed today`,
        ],
        recentItems: recent.map((order) => ({
            id: order.id,
            title: `Laundry #${order.id.slice(-5)}`,
            subtitle: `${order.items.reduce((sum, item) => sum + item.quantity, 0)} items • ${order.items[0]?.name ?? 'Laundry'}`,
            status: order.status,
            amount: formatCurrency((0, serializers_1.toNumber)(order.total)),
            meta: order.createdAt.toISOString(),
        })),
        actionLabel: 'Open Laundry Queue',
    };
}
async function buildDoctorSummary(todayStart, bindings) {
    const [availableDoctors, appointmentsToday, videoToday, recent] = await Promise.all([
        db_1.prisma.doctor.count({
            where: {
                isAvailable: true,
                ...(bindings.doctorIds.length === 0
                    ? {}
                    : { id: { in: bindings.doctorIds } }),
            },
        }),
        db_1.prisma.appointment.count({
            where: {
                appointmentAt: { gte: todayStart },
                ...(bindings.doctorIds.length === 0
                    ? {}
                    : { doctorId: { in: bindings.doctorIds } }),
            },
        }),
        db_1.prisma.appointment.count({
            where: {
                appointmentAt: { gte: todayStart },
                appointmentType: 'video',
                ...(bindings.doctorIds.length === 0
                    ? {}
                    : { doctorId: { in: bindings.doctorIds } }),
            },
        }),
        db_1.prisma.appointment.findMany({
            where: bindings.doctorIds.length === 0
                ? {}
                : { doctorId: { in: bindings.doctorIds } },
            include: { doctor: true },
            orderBy: { appointmentAt: 'asc' },
            take: 4,
        }),
    ]);
    return {
        module: 'doctor',
        title: 'Doctor Practice',
        subtitle: bindings.doctorIds.length === 0
            ? 'Appointments, patient flow, and remote consultations across the platform.'
            : 'Appointments, patient flow, and remote consultations for bound doctors.',
        metrics: [
            `${availableDoctors} available doctors`,
            `${appointmentsToday} appointments scheduled today`,
            `${videoToday} video consultations today`,
        ],
        recentItems: recent.map((appointment) => ({
            id: appointment.id,
            title: appointment.doctor.name,
            subtitle: `${appointment.timeSlot} • ${appointment.appointmentType}`,
            status: appointment.status,
            amount: '',
            meta: appointment.appointmentAt.toISOString(),
        })),
        actionLabel: 'Open Appointments',
    };
}
async function buildDeliverySummary(module, moduleType, title, subtitle, todayStart, userId) {
    const assignedWhere = {
        moduleType,
        deliveryUserId: userId,
    };
    const [activeAssigned, completedToday, recent, openQueue, claimableOrder] = await Promise.all([
        db_1.prisma.order.count({
            where: {
                ...assignedWhere,
                status: { in: liveOrderStatuses },
            },
        }),
        db_1.prisma.order.count({
            where: {
                ...assignedWhere,
                status: client_1.OrderStatus.COMPLETED,
                updatedAt: { gte: todayStart },
            },
        }),
        db_1.prisma.order.findMany({
            where: assignedWhere,
            include: { items: true },
            orderBy: { createdAt: 'desc' },
            take: 3,
        }),
        db_1.prisma.order.count({
            where: {
                moduleType,
                deliveryUserId: null,
                status: { in: liveOrderStatuses },
            },
        }),
        db_1.prisma.order.findFirst({
            where: {
                moduleType,
                deliveryUserId: null,
                status: { in: liveOrderStatuses },
            },
            include: { items: true },
            orderBy: { createdAt: 'asc' },
        }),
    ]);
    return {
        module: module.toLowerCase(),
        title,
        subtitle: `${subtitle} Assigned work is scoped to this courier profile.`,
        metrics: [
            `${activeAssigned} active assigned deliveries`,
            `${completedToday} deliveries completed today`,
            `${openQueue} open requests waiting`,
        ],
        recentItems: orderRecentItems(recent, formatModule(moduleType)),
        actionLabel: 'Accept Delivery',
        highlightedRequest: highlightFromItem(claimableOrder == null
            ? null
            : orderRecentItems([claimableOrder], formatModule(moduleType))[0] ?? null, module.toLowerCase(), 'Accept Delivery'),
    };
}
async function buildRideSummary(todayStart, userId) {
    const activeRideStatuses = [
        client_1.RideStatus.REQUESTED,
        client_1.RideStatus.ACCEPTED,
        client_1.RideStatus.DRIVER_ARRIVING,
        client_1.RideStatus.IN_PROGRESS,
    ];
    const [activeTrips, completedToday, recent, openQueue, claimableRide] = await Promise.all([
        db_1.prisma.rideBooking.count({
            where: {
                driverUserId: userId,
                status: { in: activeRideStatuses },
            },
        }),
        db_1.prisma.rideBooking.count({
            where: {
                driverUserId: userId,
                status: client_1.RideStatus.COMPLETED,
                updatedAt: { gte: todayStart },
            },
        }),
        db_1.prisma.rideBooking.findMany({
            where: { driverUserId: userId },
            include: { rideCategory: true },
            orderBy: { createdAt: 'desc' },
            take: 3,
        }),
        db_1.prisma.rideBooking.count({
            where: {
                driverUserId: null,
                status: client_1.RideStatus.REQUESTED,
            },
        }),
        db_1.prisma.rideBooking.findFirst({
            where: {
                driverUserId: null,
                status: client_1.RideStatus.REQUESTED,
            },
            include: { rideCategory: true },
            orderBy: { createdAt: 'asc' },
        }),
    ]);
    return {
        module: 'ride',
        title: 'Ride Operations',
        subtitle: 'Assigned trips and nearby ride demand for this rider profile.',
        metrics: [
            `${activeTrips} active assigned trips`,
            `${completedToday} rides completed today`,
            `${openQueue} open ride requests`,
        ],
        recentItems: recent.map((ride) => ({
            id: ride.id,
            title: `${ride.rideCategory.name} Ride`,
            subtitle: `${ride.pickupLabel} -> ${ride.dropoffLabel}`,
            status: ride.status,
            amount: formatCurrency((0, serializers_1.toNumber)(ride.total)),
            meta: ride.etaLabel ?? '',
        })),
        actionLabel: 'Accept Ride',
        highlightedRequest: claimableRide == null
            ? null
            : highlightFromItem({
                id: claimableRide.id,
                title: `${claimableRide.rideCategory.name} Ride`,
                subtitle: `${claimableRide.pickupLabel} -> ${claimableRide.dropoffLabel}`,
                status: claimableRide.status,
                amount: formatCurrency((0, serializers_1.toNumber)(claimableRide.total)),
                meta: claimableRide.etaLabel ?? '',
            }, 'ride', 'Accept Ride'),
    };
}
async function buildDashboard(profile) {
    const todayStart = startOfToday();
    const bindings = normalizeBindings(profile.bindings);
    switch (profile.type) {
        case client_1.ProProfileType.SHOP: {
            const summaries = await Promise.all(profile.activeModules.map((module) => {
                switch (module) {
                    case client_1.ProModule.SHOPPING:
                        return buildShoppingSummary(todayStart, bindings, profile.businessName);
                    case client_1.ProModule.FOOD:
                        return buildFoodSummary(todayStart, bindings, profile.businessName);
                    case client_1.ProModule.PHARMACY:
                        return buildPharmacySummary(todayStart, bindings, profile.businessName);
                    default:
                        return Promise.resolve(null);
                }
            }));
            const modules = summaries.filter(isPresent);
            const pendingTotal = modules.reduce((sum, item) => {
                const raw = item.metrics[1]?.split(' ')[0] ?? '0';
                return sum + Number(raw);
            }, 0);
            return {
                headline: 'Store operations',
                stats: [
                    {
                        key: 'modules',
                        title: 'Live modules',
                        value: `${modules.length}`,
                        trend: 'Enabled for this profile',
                        isUp: true,
                    },
                    {
                        key: 'pending',
                        title: 'Pending orders',
                        value: `${pendingTotal}`,
                    },
                    {
                        key: 'entities',
                        title: 'Workstreams',
                        value: `${modules.length}`,
                    },
                    {
                        key: 'alerts',
                        title: 'Attention items',
                        value: `${modules.length + 2}`,
                    },
                ],
                moduleSummaries: modules,
            };
        }
        case client_1.ProProfileType.PROVIDER: {
            const summaries = await Promise.all(profile.activeModules.map((module) => {
                switch (module) {
                    case client_1.ProModule.SERVICES:
                        return buildServicesSummary(todayStart, bindings);
                    case client_1.ProModule.LAUNDRY:
                        return buildLaundrySummary(todayStart, bindings);
                    default:
                        return Promise.resolve(null);
                }
            }));
            const modules = summaries.filter(isPresent);
            const activeWork = modules.reduce((sum, item) => {
                const raw = item.module === 'services'
                    ? item.metrics[2]?.split(' ')[0]
                    : item.metrics[1]?.split(' ')[0];
                return sum + Number(raw ?? '0');
            }, 0);
            const completedWork = modules.reduce((sum, item) => {
                const raw = item.module === 'services'
                    ? item.metrics[3]?.split(' ')[0]
                    : item.metrics[2]?.split(' ')[0];
                return sum + Number(raw ?? '0');
            }, 0);
            return {
                headline: 'Provider operations',
                stats: [
                    {
                        key: 'jobs',
                        title: 'Upcoming jobs',
                        value: `${activeWork}`,
                    },
                    {
                        key: 'completed',
                        title: 'Completed today',
                        value: `${completedWork}`,
                    },
                    { key: 'teams', title: 'Active pipelines', value: `${modules.length}` },
                    { key: 'ontime', title: 'Service modules', value: `${modules.length}` },
                ],
                moduleSummaries: modules,
            };
        }
        case client_1.ProProfileType.DOCTOR: {
            const summary = await buildDoctorSummary(todayStart, bindings);
            return {
                headline: 'Doctor operations',
                scopeNote: 'Live appointment data is scoped to bound doctors when a match is found, with platform-wide fallback otherwise.',
                stats: [
                    { key: 'patients', title: 'Patients today', value: summary.metrics[1].split(' ')[0] ?? '0' },
                    { key: 'video', title: 'Video queue', value: summary.metrics[2].split(' ')[0] ?? '0' },
                    { key: 'clinic', title: 'Available doctors', value: summary.metrics[0].split(' ')[0] ?? '0' },
                    { key: 'notes', title: 'Upcoming consults', value: `${summary.recentItems.length}` },
                ],
                moduleSummaries: [summary],
            };
        }
        case client_1.ProProfileType.DELIVERY: {
            const summaries = await Promise.all(profile.activeModules.map((module) => {
                switch (module) {
                    case client_1.ProModule.SHOPPING_DELIVERY:
                        return buildDeliverySummary(module, client_1.ModuleType.SHOPPING, 'Shopping Delivery', 'Shopping order dispatch queue.', todayStart, profile.userId);
                    case client_1.ProModule.FOOD_DELIVERY:
                        return buildDeliverySummary(module, client_1.ModuleType.FOOD, 'Food Delivery', 'Food pickup and delivery queue.', todayStart, profile.userId);
                    case client_1.ProModule.PHARMACY_DELIVERY:
                        return buildDeliverySummary(module, client_1.ModuleType.PHARMACY, 'Pharmacy Delivery', 'Pharmacy dispatch queue.', todayStart, profile.userId);
                    default:
                        return Promise.resolve(null);
                }
            }));
            const modules = summaries.filter(isPresent);
            const highlighted = modules.find((module) => module.highlightedRequest != null)
                ?.highlightedRequest ?? null;
            const activeAssigned = modules.reduce((sum, item) => sum + Number(item.metrics[0]?.split(' ')[0] ?? '0'), 0);
            const openQueue = modules.reduce((sum, item) => sum + Number(item.metrics[2]?.split(' ')[0] ?? '0'), 0);
            const completedToday = modules.reduce((sum, item) => sum + Number(item.metrics[1]?.split(' ')[0] ?? '0'), 0);
            return {
                headline: 'Delivery operations',
                scopeNote: 'Assigned delivery work is scoped to this courier profile, with the next available request surfaced for claiming.',
                stats: [
                    { key: 'active', title: 'Active requests', value: `${activeAssigned}` },
                    { key: 'completed', title: 'Completed today', value: `${completedToday}` },
                    { key: 'queue', title: 'Dispatch lanes', value: `${modules.length}` },
                    { key: 'coverage', title: 'Open queue', value: `${openQueue}` },
                ],
                moduleSummaries: modules,
                highlightedRequest: highlighted,
            };
        }
        case client_1.ProProfileType.RIDER: {
            const summary = await buildRideSummary(todayStart, profile.userId);
            return {
                headline: 'Ride operations',
                scopeNote: 'Assigned trips are scoped to this rider profile, with the next open ride request available to claim.',
                stats: [
                    { key: 'earnings_proxy', title: 'Trips today', value: `${summary.recentItems.length}` },
                    { key: 'active', title: 'Active trips', value: summary.metrics[0].split(' ')[0] ?? '0' },
                    { key: 'queue', title: 'Open requests', value: summary.metrics[2].split(' ')[0] ?? '0' },
                    { key: 'completed', title: 'Completed today', value: summary.metrics[1].split(' ')[0] ?? '0' },
                ],
                moduleSummaries: [summary],
                highlightedRequest: summary.highlightedRequest,
            };
        }
    }
}
router.post('/:userId/claim-delivery', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = claimDeliverySchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DELIVERY) {
        return res.status(404).json({ error: 'Delivery pro profile not found.' });
    }
    if (!profile.isOnline) {
        return res.status(403).json({ error: 'Turn online before claiming deliveries.' });
    }
    const allowedModuleTypes = profile.activeModules
        .map(deliveryModuleTypeForProfileModule)
        .filter(isPresent);
    const order = await db_1.prisma.order.findUnique({
        where: { id: body.orderId },
    });
    const isAllowedModule = order
        ? allowedModuleTypes.some((moduleType) => moduleType === order.moduleType)
        : false;
    if (!order || !isAllowedModule) {
        return res.status(404).json({ error: 'Delivery request not found.' });
    }
    if (order.deliveryUserId && order.deliveryUserId !== userId) {
        return res.status(409).json({ error: 'Delivery request already claimed.' });
    }
    if (terminalOrderStatuses.includes(order.status)) {
        return res
            .status(409)
            .json({ error: 'Delivery request is no longer available.' });
    }
    // Claim atomically: the where clause re-checks ownership so two couriers
    // racing on the same request cannot both succeed.
    const claimResult = await db_1.prisma.order.updateMany({
        where: {
            id: order.id,
            OR: [{ deliveryUserId: null }, { deliveryUserId: userId }],
        },
        data: {
            deliveryUserId: userId,
            status: order.status === client_1.OrderStatus.PENDING ||
                order.status === client_1.OrderStatus.CONFIRMED ||
                order.status === client_1.OrderStatus.PROCESSING
                ? client_1.OrderStatus.DISPATCHED
                : order.status,
        },
    });
    if (claimResult.count === 0) {
        return res.status(409).json({ error: 'Delivery request already claimed.' });
    }
    const updatedOrder = await db_1.prisma.order.findUnique({
        where: { id: order.id },
        include: { items: true },
    });
    if (!updatedOrder) {
        return res.status(404).json({ error: 'Delivery request not found.' });
    }
    await notifyOrderLifecycle({
        userId: updatedOrder.userId,
        orderId: updatedOrder.id,
        moduleType: updatedOrder.moduleType,
        status: updatedOrder.status,
        event: 'claimed',
    });
    res.json({
        id: updatedOrder.id,
        moduleType: updatedOrder.moduleType,
        status: updatedOrder.status,
        deliveryUserId: updatedOrder.deliveryUserId,
    });
}));
router.post('/:userId/claim-ride', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = claimRideSchema.parse(req.body);
    const [profile, user] = await Promise.all([
        db_1.prisma.proProfile.findUnique({
            where: { userId },
        }),
        db_1.prisma.user.findUnique({
            where: { id: userId },
        }),
    ]);
    if (!profile || profile.type !== client_1.ProProfileType.RIDER) {
        return res.status(404).json({ error: 'Rider pro profile not found.' });
    }
    if (!profile.isOnline) {
        return res.status(403).json({ error: 'Turn online before claiming rides.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.RIDE)) {
        return res.status(400).json({ error: 'Ride module is not enabled for this profile.' });
    }
    const ride = await db_1.prisma.rideBooking.findUnique({
        where: { id: body.rideId },
        include: { rideCategory: true },
    });
    if (!ride) {
        return res.status(404).json({ error: 'Ride request not found.' });
    }
    if (ride.driverUserId && ride.driverUserId !== userId) {
        return res.status(409).json({ error: 'Ride request already claimed.' });
    }
    const driverName = user == null
        ? ride.driverName
        : `${user.firstName} ${user.lastName}`.trim();
    const updatedRide = await db_1.prisma.rideBooking.update({
        where: { id: ride.id },
        data: {
            driverUserId: userId,
            driverName: driverName || ride.driverName,
            driverPhone: user?.phone ?? ride.driverPhone,
            status: ride.status === client_1.RideStatus.REQUESTED ? client_1.RideStatus.ACCEPTED : ride.status,
        },
    });
    await notifyRideLifecycle({
        userId: updatedRide.userId,
        rideId: updatedRide.id,
        status: updatedRide.status,
        pickupLabel: updatedRide.pickupLabel,
        event: 'claimed',
    });
    res.json({
        id: updatedRide.id,
        status: updatedRide.status,
        driverUserId: updatedRide.driverUserId,
        driverName: updatedRide.driverName,
        driverPhone: updatedRide.driverPhone,
    });
}));
router.post('/:userId/delivery-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateDeliveryStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DELIVERY) {
        return res.status(404).json({ error: 'Delivery pro profile not found.' });
    }
    const order = await db_1.prisma.order.findUnique({
        where: { id: body.orderId },
    });
    if (!order || order.deliveryUserId !== userId) {
        return res.status(404).json({ error: 'Assigned delivery request not found.' });
    }
    if (order.status === body.status) {
        return res.json({
            id: order.id,
            status: order.status,
            deliveryUserId: order.deliveryUserId,
        });
    }
    // Couriers may only advance their delivery forward one step at a time.
    const allowedDeliveryTransitions = {
        [client_1.OrderStatus.DISPATCHED]: [client_1.OrderStatus.IN_PROGRESS],
        [client_1.OrderStatus.IN_PROGRESS]: [client_1.OrderStatus.COMPLETED],
    };
    if (!(allowedDeliveryTransitions[order.status] ?? []).includes(body.status)) {
        return res.status(409).json({
            error: `Invalid status transition from ${order.status} to ${body.status} for this delivery.`,
        });
    }
    const updatedOrder = await db_1.prisma.order.update({
        where: { id: order.id },
        data: { status: body.status },
    });
    await notifyOrderLifecycle({
        userId: updatedOrder.userId,
        orderId: updatedOrder.id,
        moduleType: updatedOrder.moduleType,
        status: updatedOrder.status,
        event: 'status',
    });
    res.json({
        id: updatedOrder.id,
        status: updatedOrder.status,
        deliveryUserId: updatedOrder.deliveryUserId,
    });
}));
router.post('/:userId/ride-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateRideStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.RIDER) {
        return res.status(404).json({ error: 'Rider pro profile not found.' });
    }
    const ride = await db_1.prisma.rideBooking.findUnique({
        where: { id: body.rideId },
    });
    if (!ride || ride.driverUserId !== userId) {
        return res.status(404).json({ error: 'Assigned ride request not found.' });
    }
    const updatedRide = await db_1.prisma.rideBooking.update({
        where: { id: ride.id },
        data: { status: body.status },
    });
    await notifyRideLifecycle({
        userId: updatedRide.userId,
        rideId: updatedRide.id,
        status: updatedRide.status,
        pickupLabel: updatedRide.pickupLabel,
        event: 'status',
    });
    res.json({
        id: updatedRide.id,
        status: updatedRide.status,
        driverUserId: updatedRide.driverUserId,
    });
}));
router.post('/:userId/shop-order-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateShopOrderStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const todayStart = startOfToday();
    const order = await db_1.prisma.order.findUnique({
        where: { id: body.orderId },
        include: {
            items: {
                include: {
                    product: {
                        select: {
                            shopId: true,
                            metadata: true,
                        },
                    },
                },
            },
        },
    });
    if (!order) {
        return res.status(404).json({ error: 'Order not found.' });
    }
    if (!hasShopOrderAccess(bindings, order)) {
        return res.status(403).json({ error: 'Order is not assigned to this shop profile.' });
    }
    const updatedOrder = await db_1.prisma.order.update({
        where: { id: order.id },
        data: { status: body.status },
    });
    await notifyOrderLifecycle({
        userId: updatedOrder.userId,
        orderId: updatedOrder.id,
        moduleType: updatedOrder.moduleType,
        status: updatedOrder.status,
        event: 'status',
    });
    res.json({
        id: updatedOrder.id,
        status: updatedOrder.status,
        moduleType: updatedOrder.moduleType,
    });
}));
router.post('/:userId/provider-order-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateProviderOrderStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const serviceProviders = bindings.providerIds.length === 0
        ? []
        : await db_1.prisma.homeServiceProvider.findMany({
            where: { id: { in: bindings.providerIds } },
            select: {
                id: true,
                isAvailable: true,
                availabilityJson: true,
            },
        });
    const order = await db_1.prisma.order.findUnique({
        where: { id: body.orderId },
        include: {
            address: {
                select: {
                    latitude: true,
                    longitude: true,
                },
            },
            items: {
                select: {
                    id: true,
                    externalRefId: true,
                    metadata: true,
                },
            },
        },
    });
    if (!order) {
        return res.status(404).json({ error: 'Order not found.' });
    }
    const firstItem = order.items[0];
    if (order.status === body.status) {
        return res.json({
            id: order.id,
            status: order.status,
            moduleType: order.moduleType,
        });
    }
    const allowedTransitions = allowedProviderOrderTransitions(order.moduleType, order.status);
    if (!allowedTransitions.includes(body.status)) {
        return res.status(409).json({
            error: `Invalid status transition from ${order.status} to ${body.status} for this booking.`,
        });
    }
    const firstItemMetadata = firstItem?.metadata &&
        typeof firstItem.metadata === 'object' &&
        !Array.isArray(firstItem.metadata)
        ? { ...firstItem.metadata }
        : {};
    const assignedProviderId = assignedProviderIdFromMetadata(firstItemMetadata);
    const canAccessAssignedProvider = assignedProviderId != null && bindings.providerIds.includes(assignedProviderId);
    const canAccessDirectly = hasProviderOrderAccess(bindings, order);
    const canAccess = canAccessDirectly || canAccessAssignedProvider;
    const chooseEligibleProviderForZoneOrder = () => {
        const location = orderServiceLocation(order);
        if (location == null || serviceProviders.length === 0)
            return null;
        const candidates = serviceProviders
            .filter((provider) => provider.isAvailable)
            .map((provider) => {
            const zone = serviceZoneFromAvailabilityJson(provider.availabilityJson);
            if (!zone.enabled ||
                zone.centerLatitude == null ||
                zone.centerLongitude == null) {
                return null;
            }
            const distanceKm = haversineDistanceKm(zone.centerLatitude, zone.centerLongitude, location.latitude, location.longitude);
            if (distanceKm >
                effectiveServiceZoneRadiusKm(zone.radiusKm, order.moduleType)) {
                return null;
            }
            return { providerId: provider.id, distanceKm };
        })
            .filter((entry) => entry != null);
        candidates.sort((left, right) => left.distanceKm - right.distanceKm);
        return candidates.length === 0 ? null : candidates[0].providerId;
    };
    if (!canAccess) {
        const isZonePlaceholderExternalRef = firstItem?.externalRefId == null ||
            firstItem.externalRefId === 'house-help-zone';
        const isZonePlaceholderAssignedProvider = assignedProviderId == null || assignedProviderId === 'house-help-zone';
        const isZoneClaimCandidate = order.moduleType === client_1.ModuleType.HOUSE_HELP &&
            order.status === client_1.OrderStatus.PENDING &&
            body.status === client_1.OrderStatus.CONFIRMED &&
            isZonePlaceholderExternalRef &&
            isZonePlaceholderAssignedProvider;
        if (!isZoneClaimCandidate) {
            return res.status(403).json({ error: 'Order is not assigned to this provider profile.' });
        }
        const assignedByZone = chooseEligibleProviderForZoneOrder();
        if (assignedByZone == null || firstItem == null) {
            return res.status(403).json({
                error: 'No provider in your configured service zone can claim this house-help request.',
            });
        }
        const nextMetadata = {
            ...firstItemMetadata,
            dispatchMode: 'ZONE_POOL',
            assignedProviderId: assignedByZone,
            providerId: assignedByZone,
            assignedAt: new Date().toISOString(),
        };
        const updatedOrder = await db_1.prisma.$transaction(async (tx) => {
            const updated = await tx.order.update({
                where: { id: order.id },
                data: { status: body.status },
            });
            await tx.orderItem.update({
                where: { id: firstItem.id },
                data: { metadata: nextMetadata },
            });
            return updated;
        });
        await notifyOrderLifecycle({
            userId: updatedOrder.userId,
            orderId: updatedOrder.id,
            moduleType: updatedOrder.moduleType,
            status: updatedOrder.status,
            event: 'status',
        });
        return res.json({
            id: updatedOrder.id,
            status: updatedOrder.status,
            moduleType: updatedOrder.moduleType,
        });
    }
    if (order.moduleType === client_1.ModuleType.HOUSE_HELP &&
        (firstItem?.externalRefId == null ||
            firstItem?.externalRefId === 'house-help-zone') &&
        (assignedProviderId == null ||
            assignedProviderId === 'house-help-zone') &&
        body.status !== client_1.OrderStatus.CONFIRMED) {
        return res.status(409).json({
            error: 'This request must be accepted first before status updates.',
        });
    }
    const updatedOrder = await db_1.prisma.order.update({
        where: { id: order.id },
        data: { status: body.status },
    });
    await notifyOrderLifecycle({
        userId: updatedOrder.userId,
        orderId: updatedOrder.id,
        moduleType: updatedOrder.moduleType,
        status: updatedOrder.status,
        event: 'status',
    });
    res.json({
        id: updatedOrder.id,
        status: updatedOrder.status,
        moduleType: updatedOrder.moduleType,
    });
}));
router.post('/:userId/doctor-appointment-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateDoctorAppointmentStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    const appointment = await db_1.prisma.appointment.findUnique({
        where: { id: body.appointmentId },
    });
    if (!appointment) {
        return res.status(404).json({ error: 'Appointment not found.' });
    }
    if (bindings.doctorIds.length === 0 ||
        !bindings.doctorIds.includes(appointment.doctorId)) {
        return res.status(403).json({ error: 'Appointment is not assigned to this doctor profile.' });
    }
    const updatedAppointment = await db_1.prisma.appointment.update({
        where: { id: appointment.id },
        data: { status: body.status },
    });
    await notifyAppointmentLifecycle({
        userId: updatedAppointment.userId,
        appointmentId: updatedAppointment.id,
        doctorId: updatedAppointment.doctorId,
        status: updatedAppointment.status,
    });
    res.json({
        id: updatedAppointment.id,
        status: updatedAppointment.status,
        doctorId: updatedAppointment.doctorId,
        appointmentAt: updatedAppointment.appointmentAt,
    });
}));
router.get('/:userId/shop-queue', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const canShopping = profile.activeModules.includes(client_1.ProModule.SHOPPING);
    const canFood = profile.activeModules.includes(client_1.ProModule.FOOD);
    const canPharmacy = profile.activeModules.includes(client_1.ProModule.PHARMACY);
    const [shoppingOrders, foodOrders, pharmacyCandidates] = await Promise.all([
        !canShopping || bindings.shoppingStoreIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: client_1.ModuleType.SHOPPING,
                    items: {
                        some: {
                            product: {
                                shopId: { in: bindings.shoppingStoreIds },
                            },
                        },
                    },
                },
                include: {
                    user: {
                        select: { firstName: true, lastName: true, phone: true },
                    },
                    address: { select: { line1: true } },
                    items: {
                        include: {
                            product: {
                                select: { shopId: true, metadata: true },
                            },
                            medicine: {
                                select: {
                                    pharmacy: {
                                        select: { name: true },
                                    },
                                },
                            },
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 100,
            }),
        !canFood || bindings.restaurantNames.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: client_1.ModuleType.FOOD,
                    items: {
                        some: {
                            brand: { in: bindings.restaurantNames },
                        },
                    },
                },
                include: {
                    user: {
                        select: { firstName: true, lastName: true, phone: true },
                    },
                    address: { select: { line1: true } },
                    items: {
                        include: {
                            product: {
                                select: { shopId: true, metadata: true },
                            },
                            medicine: {
                                select: {
                                    pharmacy: {
                                        select: { name: true },
                                    },
                                },
                            },
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 100,
            }),
        !canPharmacy
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: { moduleType: client_1.ModuleType.PHARMACY },
                include: {
                    user: {
                        select: { firstName: true, lastName: true, phone: true },
                    },
                    address: { select: { line1: true } },
                    items: {
                        include: {
                            product: {
                                select: { shopId: true, metadata: true },
                            },
                            medicine: {
                                select: {
                                    pharmacy: {
                                        select: { name: true },
                                    },
                                },
                            },
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 100,
            }),
    ]);
    const pharmacyOrders = !canPharmacy || bindings.pharmacyBusinesses.length === 0
        ? []
        : pharmacyCandidates.filter((order) => pharmacyOrderMatchesBindings(bindings, order.items));
    const items = [...shoppingOrders, ...foodOrders, ...pharmacyOrders]
        .sort((left, right) => right.createdAt.getTime() - left.createdAt.getTime())
        .map((order) => serializeQueueOrderItem(order));
    res.json(items);
}));
router.get('/:userId/provider-queue', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const canServices = profile.activeModules.includes(client_1.ProModule.SERVICES);
    const canLaundry = profile.activeModules.includes(client_1.ProModule.LAUNDRY);
    const [serviceProviders, serviceCandidates, laundryOrders] = await Promise.all([
        !canServices || bindings.providerIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.homeServiceProvider.findMany({
                where: { id: { in: bindings.providerIds } },
                select: {
                    id: true,
                    isAvailable: true,
                    availabilityJson: true,
                    category: {
                        select: { slug: true },
                    },
                },
            }),
        !canServices
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: {
                        in: [client_1.ModuleType.HOME_SERVICES, client_1.ModuleType.HOUSE_HELP],
                    },
                    status: {
                        in: [
                            client_1.OrderStatus.PENDING,
                            client_1.OrderStatus.CONFIRMED,
                            client_1.OrderStatus.IN_PROGRESS,
                            client_1.OrderStatus.PROCESSING,
                            client_1.OrderStatus.DISPATCHED,
                            client_1.OrderStatus.COMPLETED,
                        ],
                    },
                },
                include: {
                    user: {
                        select: { firstName: true, lastName: true, phone: true },
                    },
                    address: { select: { line1: true, latitude: true, longitude: true } },
                    items: {
                        include: {
                            product: {
                                select: { shopId: true, metadata: true },
                            },
                            medicine: {
                                select: {
                                    pharmacy: {
                                        select: { name: true },
                                    },
                                },
                            },
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 200,
            }),
        !canLaundry || bindings.laundryServiceIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: client_1.ModuleType.LAUNDRY,
                    items: {
                        some: {
                            externalRefId: { in: bindings.laundryServiceIds },
                        },
                    },
                },
                include: {
                    user: {
                        select: { firstName: true, lastName: true, phone: true },
                    },
                    address: { select: { line1: true, latitude: true, longitude: true } },
                    items: {
                        include: {
                            product: {
                                select: { shopId: true, metadata: true },
                            },
                            medicine: {
                                select: {
                                    pharmacy: {
                                        select: { name: true },
                                    },
                                },
                            },
                        },
                    },
                },
                orderBy: { createdAt: 'desc' },
                take: 100,
            }),
    ]);
    const serviceItems = !canServices
        ? []
        : (() => {
            const providerLookup = new Map(serviceProviders.map((provider) => [provider.id, provider]));
            const providerCanReceiveOrder = (providerId, moduleType) => {
                if (providerId == null || !bindings.providerIds.includes(providerId)) {
                    return false;
                }
                const provider = providerLookup.get(providerId);
                if (provider == null)
                    return false;
                if (moduleType === client_1.ModuleType.HOUSE_HELP) {
                    return isHouseHelpCategorySlug(provider.category?.slug);
                }
                return true;
            };
            const candidatesByOrderId = new Map();
            const pickZoneProvider = (order) => {
                if (order.moduleType === client_1.ModuleType.HOUSE_HELP) {
                    const hasHouseHelpProvider = Array.from(providerLookup.values()).some((provider) => isHouseHelpCategorySlug(provider.category?.slug));
                    if (!hasHouseHelpProvider)
                        return null;
                }
                const location = orderServiceLocation(order);
                if (location == null)
                    return null;
                const matches = Array.from(providerLookup.values())
                    .filter((provider) => {
                    if (!provider.isAvailable)
                        return false;
                    if (order.moduleType === client_1.ModuleType.HOUSE_HELP) {
                        return isHouseHelpCategorySlug(provider.category?.slug);
                    }
                    return true;
                })
                    .map((provider) => {
                    const zone = serviceZoneFromAvailabilityJson(provider.availabilityJson);
                    if (!zone.enabled ||
                        zone.centerLatitude == null ||
                        zone.centerLongitude == null) {
                        return null;
                    }
                    const distanceKm = haversineDistanceKm(zone.centerLatitude, zone.centerLongitude, location.latitude, location.longitude);
                    if (distanceKm >
                        effectiveServiceZoneRadiusKm(zone.radiusKm, order.moduleType)) {
                        return null;
                    }
                    return { providerId: provider.id, distanceKm };
                })
                    .filter((entry) => entry != null);
                matches.sort((left, right) => left.distanceKm - right.distanceKm);
                return matches.length > 0 ? matches[0] : null;
            };
            for (const order of serviceCandidates) {
                const firstItem = order.items[0];
                const directProviderId = firstItem?.externalRefId;
                const assignedProviderId = assignedProviderIdFromMetadata(firstItem?.metadata);
                if (order.moduleType === client_1.ModuleType.HOME_SERVICES) {
                    if (providerCanReceiveOrder(directProviderId, order.moduleType)) {
                        candidatesByOrderId.set(order.id, {
                            order,
                            providerIdOverride: directProviderId,
                            queueType: 'assigned',
                        });
                    }
                    continue;
                }
                if (providerCanReceiveOrder(directProviderId, order.moduleType)) {
                    candidatesByOrderId.set(order.id, {
                        order,
                        providerIdOverride: directProviderId,
                        queueType: 'assigned',
                    });
                    continue;
                }
                if (providerCanReceiveOrder(assignedProviderId, order.moduleType)) {
                    candidatesByOrderId.set(order.id, {
                        order,
                        providerIdOverride: assignedProviderId,
                        queueType: 'assigned',
                    });
                    continue;
                }
                if (order.status !== client_1.OrderStatus.PENDING) {
                    continue;
                }
                const zoneCandidate = pickZoneProvider(order);
                if (zoneCandidate == null)
                    continue;
                candidatesByOrderId.set(order.id, {
                    order,
                    providerIdOverride: zoneCandidate.providerId,
                    queueType: 'open',
                    distanceKm: zoneCandidate.distanceKm,
                });
            }
            return Array.from(candidatesByOrderId.values()).map((entry) => serializeQueueOrderItem(entry.order, {
                providerIdOverride: entry.providerIdOverride,
                queueType: entry.queueType,
                distanceKm: entry.distanceKm,
            }));
        })();
    const items = [
        ...serviceItems,
        ...laundryOrders.map((order) => serializeQueueOrderItem(order)),
    ].sort((left, right) => right.createdAt.getTime() - left.createdAt.getTime());
    res.json(items);
}));
router.get('/:userId/doctor-appointments', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    const appointments = await db_1.prisma.appointment.findMany({
        where: bindings.doctorIds.length === 0
            ? {}
            : { doctorId: { in: bindings.doctorIds } },
        include: {
            doctor: {
                select: { name: true },
            },
            user: {
                select: { firstName: true, lastName: true, phone: true },
            },
        },
        orderBy: { appointmentAt: 'asc' },
        take: 100,
    });
    res.json(appointments.map(serializeQueueAppointmentItem));
}));
router.get('/:userId/doctor-home-care-appointments', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    const appointments = await db_1.prisma.appointment.findMany({
        where: {
            ...(bindings.doctorIds.length === 0
                ? {}
                : { doctorId: { in: bindings.doctorIds } }),
            ...homeCareAppointmentFilter(),
        },
        include: {
            doctor: {
                select: { name: true },
            },
            user: {
                select: { firstName: true, lastName: true, phone: true },
            },
        },
        orderBy: { appointmentAt: 'asc' },
        take: 100,
    });
    res.json(appointments.map(serializeQueueAppointmentItem));
}));
router.get('/:userId/delivery-queue', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.DELIVERY) {
        return res.status(404).json({ error: 'Delivery pro profile not found.' });
    }
    const orders = await db_1.prisma.order.findMany({
        where: {
            moduleType: {
                in: [client_1.ModuleType.SHOPPING, client_1.ModuleType.FOOD, client_1.ModuleType.PHARMACY],
            },
            status: { in: liveOrderStatuses },
            OR: [{ deliveryUserId: null }, { deliveryUserId: userId }],
        },
        include: {
            user: {
                select: { firstName: true, lastName: true, phone: true },
            },
            address: { select: { line1: true } },
            items: {
                select: {
                    name: true,
                    brand: true,
                    quantity: true,
                    metadata: true,
                },
            },
        },
        orderBy: { createdAt: 'desc' },
        take: 100,
    });
    res.json(orders.map((order) => serializeDispatchQueueOrderItem(order, userId)));
}));
router.get('/:userId/ride-queue', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.RIDER) {
        return res.status(404).json({ error: 'Rider pro profile not found.' });
    }
    const rides = await db_1.prisma.rideBooking.findMany({
        where: {
            OR: [{ driverUserId: null }, { driverUserId: userId }],
        },
        include: {
            user: {
                select: { firstName: true, lastName: true, phone: true },
            },
            rideCategory: {
                select: { name: true },
            },
        },
        orderBy: { createdAt: 'desc' },
        take: 100,
    });
    res.json(rides.map((ride) => serializeRideQueueItem(ride, userId)));
}));
router.get('/:userId/shop-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const todayStart = startOfToday();
    const [stores, shoppingProducts, shoppingOrders, restaurants, restaurantMenuItems, foodOrders, allPharmacyProducts, pharmacyOrderCandidates,] = await Promise.all([
        bindings.shoppingStoreIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.shoppingStore.findMany({
                where: { id: { in: bindings.shoppingStoreIds } },
                select: {
                    id: true,
                    slug: true,
                    name: true,
                    tagline: true,
                    imageUrl: true,
                    isOpen: true,
                },
                orderBy: { name: 'asc' },
            }),
        bindings.shoppingStoreIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.product.findMany({
                where: {
                    moduleType: client_1.ModuleType.SHOPPING,
                    shopId: { in: bindings.shoppingStoreIds },
                },
                select: {
                    id: true,
                    shopId: true,
                    inStock: true,
                },
            }),
        bindings.shoppingStoreIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: client_1.ModuleType.SHOPPING,
                    items: {
                        some: {
                            product: {
                                shopId: { in: bindings.shoppingStoreIds },
                            },
                        },
                    },
                },
                select: {
                    status: true,
                    updatedAt: true,
                    items: {
                        select: {
                            product: {
                                select: {
                                    shopId: true,
                                },
                            },
                        },
                    },
                },
            }),
        bindings.restaurantIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.restaurant.findMany({
                where: { id: { in: bindings.restaurantIds } },
                select: {
                    id: true,
                    name: true,
                    cuisine: true,
                    imageUrl: true,
                    isOpen: true,
                },
                orderBy: { name: 'asc' },
            }),
        bindings.restaurantIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.restaurantMenuItem.findMany({
                where: {
                    restaurantId: { in: bindings.restaurantIds },
                },
                select: {
                    id: true,
                    isAvailable: true,
                    restaurantId: true,
                },
            }),
        bindings.restaurantNames.length === 0
            ? Promise.resolve([])
            : db_1.prisma.order.findMany({
                where: {
                    moduleType: client_1.ModuleType.FOOD,
                    items: {
                        some: {
                            brand: { in: bindings.restaurantNames },
                        },
                    },
                },
                select: {
                    status: true,
                    updatedAt: true,
                    items: {
                        select: {
                            brand: true,
                        },
                    },
                },
            }),
        db_1.prisma.medicine.findMany({
            where: bindings.pharmacyBusinesses.length
                ? { pharmacy: { name: { in: bindings.pharmacyBusinesses } } }
                : {},
            select: {
                id: true,
                name: true,
                inStock: true,
                price: true,
                requiresPrescription: true,
                metadata: true,
                pharmacy: {
                    select: { name: true },
                },
                category: {
                    select: {
                        name: true,
                    },
                },
            },
            orderBy: { name: 'asc' },
        }),
        db_1.prisma.order.findMany({
            where: { moduleType: client_1.ModuleType.PHARMACY },
            select: {
                status: true,
                updatedAt: true,
                items: {
                    select: {
                        productId: true,
                        brand: true,
                        metadata: true,
                        product: {
                            select: {
                                metadata: true,
                            },
                        },
                        medicine: {
                            select: {
                                pharmacy: {
                                    select: { name: true },
                                },
                            },
                        },
                    },
                },
            },
        }),
    ]);
    const pharmacyItems = bindings.pharmacyBusinesses.length === 0 ? [] : allPharmacyProducts;
    const pharmacyOrders = bindings.pharmacyBusinesses.length === 0
        ? []
        : pharmacyOrderCandidates.filter((order) => pharmacyOrderMatchesBindings(bindings, order.items));
    const shoppingProductCountByStore = new Map();
    const shoppingOutOfStockByStore = new Map();
    for (const product of shoppingProducts) {
        if (!product.shopId)
            continue;
        shoppingProductCountByStore.set(product.shopId, (shoppingProductCountByStore.get(product.shopId) ?? 0) + 1);
        if (!product.inStock) {
            shoppingOutOfStockByStore.set(product.shopId, (shoppingOutOfStockByStore.get(product.shopId) ?? 0) + 1);
        }
    }
    const shoppingLiveOrdersByStore = new Map();
    const shoppingCompletedTodayByStore = new Map();
    for (const order of shoppingOrders) {
        const shopIds = new Set(order.items
            .map((item) => item.product?.shopId)
            .filter((value) => Boolean(value)));
        for (const shopId of shopIds) {
            if (liveOrderStatuses.includes(order.status)) {
                shoppingLiveOrdersByStore.set(shopId, (shoppingLiveOrdersByStore.get(shopId) ?? 0) + 1);
            }
            if (order.status === client_1.OrderStatus.COMPLETED &&
                order.updatedAt >= todayStart) {
                shoppingCompletedTodayByStore.set(shopId, (shoppingCompletedTodayByStore.get(shopId) ?? 0) + 1);
            }
        }
    }
    const restaurantMenuCountById = new Map();
    const restaurantUnavailableCountById = new Map();
    for (const item of restaurantMenuItems) {
        const restaurantId = item.restaurantId;
        restaurantMenuCountById.set(restaurantId, (restaurantMenuCountById.get(restaurantId) ?? 0) + 1);
        if (!item.isAvailable) {
            restaurantUnavailableCountById.set(restaurantId, (restaurantUnavailableCountById.get(restaurantId) ?? 0) + 1);
        }
    }
    const foodLiveOrdersByRestaurant = new Map();
    const foodCompletedTodayByRestaurant = new Map();
    const restaurantIdByName = new Map(restaurants.map((restaurant) => [restaurant.name, restaurant.id]));
    for (const order of foodOrders) {
        const restaurantIds = new Set(order.items
            .map((item) => item.brand)
            .filter((value) => Boolean(value))
            .map((brand) => restaurantIdByName.get(brand))
            .filter((value) => Boolean(value)));
        for (const restaurantId of restaurantIds) {
            if (liveOrderStatuses.includes(order.status)) {
                foodLiveOrdersByRestaurant.set(restaurantId, (foodLiveOrdersByRestaurant.get(restaurantId) ?? 0) + 1);
            }
            if (order.status === client_1.OrderStatus.COMPLETED &&
                order.updatedAt >= todayStart) {
                foodCompletedTodayByRestaurant.set(restaurantId, (foodCompletedTodayByRestaurant.get(restaurantId) ?? 0) + 1);
            }
        }
    }
    const pharmacyBusinessNames = Array.from(new Set(pharmacyItems
        .map((product) => {
        const metadata = product.metadata &&
            typeof product.metadata === 'object' &&
            !Array.isArray(product.metadata)
            ? product.metadata
            : null;
        return metadata?.sourceBusiness?.toString();
    })
        .filter((value) => Boolean(value))));
    const pharmacyLiveOrderCount = pharmacyOrders.filter((order) => liveOrderStatuses.includes(order.status)).length;
    const pharmacyCompletedTodayCount = pharmacyOrders.filter((order) => order.status === client_1.OrderStatus.COMPLETED && order.updatedAt >= todayStart).length;
    const pharmacyOutOfStockCount = pharmacyItems.filter((product) => !product.inStock).length;
    const pharmacyPrescriptionCount = pharmacyItems.filter((product) => product.requiresPrescription).length;
    const shoppingManagedCount = stores.length;
    const shoppingActiveCount = stores.filter((store) => store.isOpen).length;
    const shoppingLiveListingCount = shoppingProducts.filter((product) => product.inStock).length;
    const shoppingAttentionCount = shoppingProducts.filter((product) => !product.inStock).length;
    const foodManagedCount = restaurants.length;
    const foodActiveCount = restaurants.filter((restaurant) => restaurant.isOpen).length;
    const foodLiveListingCount = restaurantMenuItems.filter((item) => item.isAvailable).length;
    const foodAttentionCount = restaurantMenuItems.filter((item) => !item.isAvailable).length;
    const shoppingOrdersInProgress = Array.from(shoppingLiveOrdersByStore.values()).reduce((sum, count) => sum + count, 0);
    const foodOrdersInProgress = Array.from(foodLiveOrdersByRestaurant.values()).reduce((sum, count) => sum + count, 0);
    res.json({
        shoppingSummary: {
            title: 'Shopping storefront',
            hasBindings: shoppingManagedCount > 0,
            managedCount: shoppingManagedCount,
            subtitle: shoppingManagedCount == 1
                ? '1 retail store connected'
                : `${shoppingManagedCount} retail stores connected`,
            emptyStateMessage: shoppingManagedCount == 0
                ? 'No shopping store is bound to this shop profile yet.'
                : 'Your shopping store is connected, but no storefront records are available right now.',
            metrics: [
                { 'label': 'Open stores', 'value': `${shoppingActiveCount}` },
                { 'label': 'Live listings', 'value': `${shoppingLiveListingCount}` },
                { 'label': 'Need attention', 'value': `${shoppingAttentionCount}` },
                {
                    'label': 'Orders in progress',
                    'value': `${shoppingOrdersInProgress}`,
                },
            ],
        },
        shopping: stores.map((store) => ({
            id: store.id,
            previewId: store.slug,
            name: store.name,
            enabled: store.isOpen,
            subtitle: store.tagline ?? 'Retail storefront',
            detail: `${shoppingProductCountByStore.get(store.id) ?? 0} live items • ${shoppingOutOfStockByStore.get(store.id) ?? 0} out of stock`,
            metrics: [
                `${shoppingLiveOrdersByStore.get(store.id) ?? 0} orders in progress`,
                `${shoppingCompletedTodayByStore.get(store.id) ?? 0} completed today`,
            ],
            imageUrl: store.imageUrl,
        })),
        foodSummary: {
            title: 'Food storefront',
            hasBindings: foodManagedCount > 0,
            managedCount: foodManagedCount,
            subtitle: foodManagedCount == 1
                ? '1 restaurant connected'
                : `${foodManagedCount} restaurants connected`,
            emptyStateMessage: foodManagedCount == 0
                ? 'No restaurant is bound to this shop profile yet.'
                : 'Your restaurant is connected, but no menu records are available right now.',
            metrics: [
                { 'label': 'Open restaurants', 'value': `${foodActiveCount}` },
                { 'label': 'Available dishes', 'value': `${foodLiveListingCount}` },
                { 'label': 'Need attention', 'value': `${foodAttentionCount}` },
                {
                    'label': 'Orders in progress',
                    'value': `${foodOrdersInProgress}`,
                },
            ],
        },
        food: restaurants.map((restaurant) => ({
            id: restaurant.id,
            name: restaurant.name,
            enabled: restaurant.isOpen,
            subtitle: restaurant.cuisine,
            detail: `${restaurantMenuCountById.get(restaurant.id) ?? 0} menu items • ${restaurantUnavailableCountById.get(restaurant.id) ?? 0} unavailable`,
            metrics: [
                `${foodLiveOrdersByRestaurant.get(restaurant.id) ?? 0} orders in progress`,
                `${foodCompletedTodayByRestaurant.get(restaurant.id) ?? 0} completed today`,
            ],
            imageUrl: restaurant.imageUrl,
        })),
        pharmacySummary: {
            title: 'Pharmacy storefront',
            hasBindings: pharmacyBusinessNames.length > 0,
            managedCount: pharmacyBusinessNames.length,
            subtitle: pharmacyBusinessNames.length === 0
                ? 'No pharmacy business connected'
                : pharmacyBusinessNames.length == 1
                    ? '1 pharmacy business connected'
                    : `${pharmacyBusinessNames.length} pharmacy businesses connected`,
            emptyStateMessage: pharmacyBusinessNames.length === 0
                ? 'No pharmacy business is bound to this shop profile yet.'
                : 'Your pharmacy is connected, but no medicines are listed yet.',
            metrics: [
                { 'label': 'Listed medicines', 'value': `${pharmacyItems.length}` },
                { 'label': 'Prescription items', 'value': `${pharmacyPrescriptionCount}` },
                { 'label': 'Need attention', 'value': `${pharmacyOutOfStockCount}` },
                { 'label': 'Orders in progress', 'value': `${pharmacyLiveOrderCount}` },
            ],
        },
        pharmacy: pharmacyItems.map((product) => {
            const sourceBusiness = product.pharmacy?.name ?? 'Pharmacy';
            return {
                id: product.id,
                name: product.name,
                enabled: product.inStock,
                subtitle: product.category?.name ?? 'Medicine',
                detail: `${formatCurrency((0, serializers_1.toNumber)(product.price))} • ${product.requiresPrescription
                    ? 'Prescription required'
                    : 'Over the counter'}`,
                metrics: [
                    sourceBusiness,
                    '$pharmacyCompletedTodayCount completed today',
                ],
            };
        }),
    });
}));
router.post('/:userId/shopping-store', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createShoppingStoreSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.SHOPPING)) {
        return res.status(400).json({
            error: 'Shopping is not enabled for this shop profile.',
        });
    }
    const storeName = body.name?.trim() || profile.businessName.trim();
    const matchingStore = await db_1.prisma.shoppingStore.findFirst({
        where: {
            name: {
                equals: storeName,
                mode: 'insensitive',
            },
        },
    });
    const store = matchingStore ??
        (await (async () => {
            const slug = await ensureUniqueSlug(storeName || `store-${userId.slice(-6)}`, async (candidate) => Boolean(await db_1.prisma.shoppingStore.findUnique({
                where: { slug: candidate },
                select: { id: true },
            })));
            return db_1.prisma.shoppingStore.create({
                data: {
                    id: (0, crypto_1.randomUUID)(),
                    name: storeName,
                    slug,
                    tagline: body.tagline?.trim() || 'New store on EdaLab',
                    description: body.description?.trim() || null,
                    imageUrl: body.imageUrl?.trim() || null,
                    isOpen: true,
                },
            });
        })());
    if (matchingStore) {
        await db_1.prisma.shoppingStore.update({
            where: { id: matchingStore.id },
            data: {
                tagline: body.tagline?.trim() || matchingStore.tagline,
                description: body.description?.trim() || matchingStore.description,
                imageUrl: body.imageUrl?.trim() || matchingStore.imageUrl,
            },
        });
    }
    const resolvedBindings = await resolveBindings(profile.businessName, profile.activeModules);
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, resolvedBindings);
    const bindings = {
        ...resolvedBindings,
        laundryServiceIds: ownedLaundryServiceIds,
        shoppingStoreIds: Array.from(new Set([...resolvedBindings.shoppingStoreIds, store.id])),
    };
    await db_1.prisma.proProfile.update({
        where: { userId },
        data: {
            bindings,
        },
    });
    res.status(matchingStore ? 200 : 201).json({
        id: store.id,
        slug: store.slug,
        name: store.name,
        created: matchingStore == null,
        bindings,
    });
}));
router.post('/:userId/restaurant', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createRestaurantSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.FOOD)) {
        return res.status(400).json({
            error: 'Food is not enabled for this shop profile.',
        });
    }
    const restaurantName = body.name?.trim() || profile.businessName.trim();
    const matchingRestaurant = await db_1.prisma.restaurant.findFirst({
        where: {
            name: {
                equals: restaurantName,
                mode: 'insensitive',
            },
        },
    });
    const restaurant = matchingRestaurant ??
        (await db_1.prisma.restaurant.create({
            data: {
                id: (0, crypto_1.randomUUID)(),
                name: restaurantName,
                cuisine: body.cuisine?.trim() || 'General',
                imageUrl: body.imageUrl?.trim() || null,
                isOpen: true,
                redeemCode: await nextRestaurantRedeemCode(),
            },
        }));
    if (matchingRestaurant) {
        const nextCuisine = body.cuisine?.trim();
        const shouldUpdateCuisine = nextCuisine != null &&
            nextCuisine.length > 0 &&
            nextCuisine !== matchingRestaurant.cuisine;
        const shouldUpdateImage = body.imageUrl != null;
        if (shouldUpdateCuisine || shouldUpdateImage) {
            await db_1.prisma.restaurant.update({
                where: { id: matchingRestaurant.id },
                data: {
                    cuisine: shouldUpdateCuisine ? nextCuisine : undefined,
                    imageUrl: shouldUpdateImage ? body.imageUrl?.trim() || null : undefined,
                },
            });
        }
    }
    const resolvedBindings = await resolveBindings(profile.businessName, profile.activeModules);
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, resolvedBindings);
    const bindings = {
        ...resolvedBindings,
        laundryServiceIds: ownedLaundryServiceIds,
        restaurantIds: Array.from(new Set([...resolvedBindings.restaurantIds, restaurant.id])),
        restaurantNames: Array.from(new Set([...resolvedBindings.restaurantNames, restaurant.name])),
    };
    await db_1.prisma.proProfile.update({
        where: { userId },
        data: {
            bindings,
        },
    });
    res.status(matchingRestaurant ? 200 : 201).json({
        id: restaurant.id,
        name: restaurant.name,
        created: matchingRestaurant == null,
        bindings,
    });
}));
// POST /pro/:userId/restaurant/redeem — link an existing restaurant to this
// shop profile by redeeming its secret code. Intended for owners whose
// restaurant already exists in the catalog but is not yet bound to a profile.
router.post('/:userId/restaurant/redeem', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = redeemRestaurantSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.FOOD)) {
        return res.status(400).json({
            error: 'Food is not enabled for this shop profile.',
        });
    }
    const code = body.code.trim().toUpperCase();
    const restaurant = await db_1.prisma.restaurant.findUnique({
        where: { redeemCode: code },
    });
    if (!restaurant) {
        return res.status(404).json({
            error: 'Invalid redeem code. Check the code and try again.',
        });
    }
    // If the restaurant is already bound to another profile, reject so one
    // restaurant cannot be claimed by two different shops.
    const existingOwner = await db_1.prisma.proProfile.findFirst({
        where: {
            id: { not: profile.id },
            type: client_1.ProProfileType.SHOP,
            bindings: {
                path: ['restaurantIds'],
                array_contains: restaurant.id,
            },
        },
        select: { userId: true },
    });
    if (existingOwner) {
        return res.status(409).json({
            error: 'This restaurant is already linked to another shop profile.',
        });
    }
    const resolvedBindings = await resolveBindings(profile.businessName, profile.activeModules);
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, resolvedBindings);
    const bindings = {
        ...resolvedBindings,
        laundryServiceIds: ownedLaundryServiceIds,
        restaurantIds: Array.from(new Set([...resolvedBindings.restaurantIds, restaurant.id])),
        restaurantNames: Array.from(new Set([...resolvedBindings.restaurantNames, restaurant.name])),
    };
    await db_1.prisma.proProfile.update({
        where: { userId },
        data: {
            bindings,
        },
    });
    res.json({
        id: restaurant.id,
        name: restaurant.name,
        cuisine: restaurant.cuisine,
        bindings,
    });
}));
router.post('/:userId/pharmacy-business', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createPharmacyBusinessSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.PHARMACY)) {
        return res.status(400).json({
            error: 'Pharmacy is not enabled for this shop profile.',
        });
    }
    const businessName = body.name?.trim() || profile.businessName.trim();
    const resolvedBindings = await resolveBindings(profile.businessName, profile.activeModules);
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, resolvedBindings);
    const bindings = {
        ...resolvedBindings,
        laundryServiceIds: ownedLaundryServiceIds,
        pharmacyBusinesses: Array.from(new Set([...resolvedBindings.pharmacyBusinesses, businessName])),
    };
    await db_1.prisma.proProfile.update({
        where: { userId },
        data: {
            bindings,
        },
    });
    res.status(201).json({
        name: businessName,
        created: true,
        bindings,
    });
}));
router.post('/:userId/home-service-provider', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createHomeServiceProviderSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.SERVICES)) {
        return res.status(400).json({
            error: 'Services is not enabled for this provider profile.',
        });
    }
    await db_1.prisma.homeServiceCategory.upsert({
        where: { id: ECOLOGICAL_CLEANING_CATEGORY.id },
        update: ECOLOGICAL_CLEANING_CATEGORY,
        create: ECOLOGICAL_CLEANING_CATEGORY,
    });
    const activeCategories = await db_1.prisma.homeServiceCategory.findMany({
        where: { active: true },
        select: { id: true, name: true, slug: true, colorHex: true, iconKey: true },
        orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }],
    });
    if (activeCategories.length == 0) {
        return res.status(400).json({ error: 'No active home-service categories found.' });
    }
    const fallbackCategory = activeCategories.find((category) => category.slug === 'house-help') ??
        activeCategories[0];
    const selectedCategory = body.categoryId == null
        ? fallbackCategory
        : activeCategories.find((category) => category.id === body.categoryId);
    if (!selectedCategory) {
        return res.status(400).json({ error: 'Selected home-service category is invalid.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const existingBindings = normalizeBindings(hydratedProfile.bindings);
    const providerName = body.name?.trim() || profile.businessName.trim();
    const existingProvider = existingBindings.providerIds.length === 0
        ? null
        : await db_1.prisma.homeServiceProvider.findFirst({
            where: {
                id: { in: existingBindings.providerIds },
                categoryId: selectedCategory.id,
                name: {
                    equals: providerName,
                    mode: 'insensitive',
                },
            },
            select: {
                id: true,
                title: true,
                yearsExperience: true,
                responseTime: true,
                location: true,
                contactPhone: true,
                about: true,
                imageUrl: true,
                startingPrice: true,
                servicesJson: true,
                highlightsJson: true,
                bookingModesJson: true,
                availabilityJson: true,
            },
        });
    const defaultBookingModes = ['Home Visit'];
    const serviceZoneInput = isHouseHelpCategorySlug(selectedCategory.slug)
        ? capServiceZoneRadiusForHouseHelp(body.serviceZone)
        : body.serviceZone;
    const baseAvailability = {
        weekdays: '08:00 AM - 06:00 PM',
        saturday: '09:00 AM - 02:00 PM',
        sunday: 'Closed',
        serviceZone: {
            enabled: true,
            centerLatitude: 11.5886,
            centerLongitude: 43.1457,
            radiusKm: 1,
        },
        houseHelpConfig: defaultHouseHelpConfig(),
    };
    const defaultAvailability = normalizeProviderAvailabilityJson({
        current: baseAvailability,
        serviceZone: serviceZoneInput,
        houseHelpConfig: body.houseHelpConfig,
    });
    const providerId = existingProvider?.id ?? (0, crypto_1.randomUUID)();
    const provider = await db_1.prisma.homeServiceProvider.upsert({
        where: { id: providerId },
        update: {
            title: body.title?.trim() || existingProvider?.title || selectedCategory.name,
            yearsExperience: body.yearsExperience == null
                ? existingProvider?.yearsExperience
                : body.yearsExperience.trim() || null,
            startingPrice: new client_1.Prisma.Decimal(body.startingPrice ?? (0, serializers_1.toNumber)(existingProvider?.startingPrice) ?? 25),
            responseTime: body.responseTime == null
                ? existingProvider?.responseTime
                : body.responseTime.trim() || null,
            location: body.location == null ? existingProvider?.location : body.location.trim() || null,
            contactPhone: body.contactPhone == null
                ? existingProvider?.contactPhone
                : body.contactPhone.trim() || null,
            about: body.about == null ? existingProvider?.about : body.about.trim() || null,
            imageUrl: body.imageUrl == null ? existingProvider?.imageUrl : body.imageUrl.trim() || null,
            servicesJson: body.services == null
                ? (existingProvider?.servicesJson ?? undefined)
                : normalizeStringList(body.services),
            highlightsJson: body.highlights == null
                ? (existingProvider?.highlightsJson ?? undefined)
                : normalizeStringList(body.highlights),
            bookingModesJson: existingProvider?.bookingModesJson == null
                ? defaultBookingModes
                : existingProvider.bookingModesJson,
            availabilityJson: normalizeProviderAvailabilityJson({
                current: existingProvider?.availabilityJson ?? defaultAvailability,
                serviceZone: serviceZoneInput,
                houseHelpConfig: body.houseHelpConfig,
            }),
            isAvailable: true,
        },
        create: {
            id: providerId,
            categoryId: selectedCategory.id,
            name: providerName,
            title: body.title?.trim() || selectedCategory.name,
            startingPrice: new client_1.Prisma.Decimal(body.startingPrice ?? 25),
            yearsExperience: body.yearsExperience?.trim() || null,
            responseTime: body.responseTime?.trim() || null,
            location: body.location?.trim() || null,
            contactPhone: body.contactPhone?.trim() || null,
            about: body.about?.trim() || null,
            imageUrl: body.imageUrl?.trim() || null,
            isAvailable: true,
            isVerified: false,
            servicesJson: normalizeStringList(body.services ?? []),
            highlightsJson: normalizeStringList(body.highlights ?? []),
            bookingModesJson: defaultBookingModes,
            availabilityJson: defaultAvailability,
        },
        select: {
            id: true,
            categoryId: true,
            name: true,
            title: true,
        },
    });
    const ownedLaundryServiceIds = await syncLaundryOwnership(profile.userId, profile.type, profile.activeModules, existingBindings);
    const bindings = {
        ...existingBindings,
        laundryServiceIds: ownedLaundryServiceIds,
        providerIds: mergeStringLists(existingBindings.providerIds, [provider.id]),
    };
    await db_1.prisma.proProfile.update({
        where: { userId },
        data: { bindings },
    });
    res.status(existingProvider == null ? 201 : 200).json({
        id: provider.id,
        name: provider.name,
        title: provider.title,
        categoryId: provider.categoryId,
        created: existingProvider == null,
        bindings,
    });
}));
router.post('/:userId/laundry-services', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createLaundryServiceSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.LAUNDRY)) {
        return res.status(400).json({
            error: 'Laundry is not enabled for this provider profile.',
        });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const existingBindings = normalizeBindings(hydratedProfile.bindings);
    const bookingConfig = normalizeLaundryServiceBookingConfig(body.bookingConfig, defaultLaundryServiceBookingConfig(body.price));
    const service = await db_1.prisma.laundryService.create({
        data: {
            id: (0, crypto_1.randomUUID)(),
            providerUserId: hydratedProfile.userId,
            name: body.name.trim(),
            description: body.description?.trim() ||
                'Professional laundry pickup, cleaning, and delivery service.',
            price: new client_1.Prisma.Decimal(body.price),
            unit: body.unit.trim(),
            iconUrl: body.iconUrl?.trim() || null,
            bookingConfigJson: bookingConfig,
            active: true,
        },
        select: {
            id: true,
            name: true,
            description: true,
            price: true,
            unit: true,
            iconUrl: true,
            bookingConfigJson: true,
            active: true,
        },
    });
    const nextBindings = {
        ...existingBindings,
        laundryServiceIds: mergeStringLists(existingBindings.laundryServiceIds, [
            service.id,
        ]),
    };
    const ownedLaundryServiceIds = await syncLaundryOwnership(hydratedProfile.userId, hydratedProfile.type, hydratedProfile.activeModules, nextBindings);
    const bindings = {
        ...nextBindings,
        laundryServiceIds: ownedLaundryServiceIds,
    };
    await db_1.prisma.proProfile.update({
        where: { id: hydratedProfile.id },
        data: { bindings },
    });
    res.status(201).json({
        id: service.id,
        name: service.name,
        description: service.description,
        price: (0, serializers_1.toNumber)(service.price) ?? 0,
        unit: service.unit,
        iconUrl: service.iconUrl,
        bookingConfig: normalizeLaundryServiceBookingConfig(service.bookingConfigJson, bookingConfig),
        enabled: service.active,
        bindings,
    });
}));
router.post('/:userId/laundry-services/:serviceId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const serviceId = (0, http_1.getParam)(req.params.serviceId, 'serviceId');
    const body = updateLaundryServiceSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    if (!profile.activeModules.includes(client_1.ProModule.LAUNDRY)) {
        return res.status(400).json({
            error: 'Laundry is not enabled for this provider profile.',
        });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    if (bindings.laundryServiceIds.length === 0 ||
        !bindings.laundryServiceIds.includes(serviceId)) {
        return res.status(403).json({
            error: 'Laundry service is not assigned to this profile.',
        });
    }
    const currentService = await db_1.prisma.laundryService.findUnique({
        where: { id: serviceId },
        select: { providerUserId: true, bookingConfigJson: true, price: true },
    });
    if (!currentService) {
        return res.status(404).json({ error: 'Laundry service not found.' });
    }
    if (currentService.providerUserId != null &&
        currentService.providerUserId !== hydratedProfile.userId) {
        return res.status(403).json({
            error: 'Laundry service is managed by another provider profile.',
        });
    }
    const currentPrice = (0, serializers_1.toNumber)(currentService.price) ?? 5;
    const existingBookingConfig = normalizeLaundryServiceBookingConfig(currentService.bookingConfigJson, currentService.bookingConfigJson == null
        ? unconfiguredLaundryServiceBookingConfig(currentPrice)
        : defaultLaundryServiceBookingConfig(currentPrice));
    const nextBookingConfig = body.bookingConfig == null
        ? existingBookingConfig
        : normalizeLaundryServiceBookingConfig(body.bookingConfig, existingBookingConfig);
    const updatedService = await db_1.prisma.laundryService.update({
        where: { id: serviceId },
        data: {
            providerUserId: hydratedProfile.userId,
            name: body.name == null ? undefined : body.name.trim(),
            description: body.description == null ? undefined : body.description.trim(),
            price: body.price == null ? undefined : new client_1.Prisma.Decimal(body.price),
            unit: body.unit == null ? undefined : body.unit.trim(),
            iconUrl: body.iconUrl == null ? undefined : body.iconUrl.trim() || null,
            bookingConfigJson: body.bookingConfig == null ? undefined : nextBookingConfig,
            active: body.active,
        },
        select: {
            id: true,
            name: true,
            description: true,
            price: true,
            unit: true,
            iconUrl: true,
            bookingConfigJson: true,
            active: true,
        },
    });
    res.json({
        id: updatedService.id,
        name: updatedService.name,
        description: updatedService.description,
        price: (0, serializers_1.toNumber)(updatedService.price) ?? 0,
        unit: updatedService.unit,
        iconUrl: updatedService.iconUrl,
        bookingConfig: normalizeLaundryServiceBookingConfig(updatedService.bookingConfigJson, nextBookingConfig),
        enabled: updatedService.active,
    });
}));
router.post('/:userId/shopping-products', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = createShoppingProductSchema.parse(req.body);
    const requestedModule = body.module === 'pharmacy' ? 'pharmacy' : 'shopping';
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    let moduleType;
    let shopId = null;
    let sourceBusiness;
    if (requestedModule === 'pharmacy') {
        if (!profile.activeModules.includes(client_1.ProModule.PHARMACY)) {
            // Graceful empty response: the profile-management screen fetches both
            // shopping and pharmacy product lists for every shop profile, so a
            // food-only shop must get an empty payload here rather than a 400
            // that would fail the whole details load.
            return res.json({
                module: requestedModule,
                stores: [],
                products: [],
            });
        }
        if (bindings.pharmacyBusinesses.length === 0) {
            return res.status(400).json({
                error: 'No pharmacy business is bound to this shop profile yet.',
            });
        }
        const requestedBusiness = body.businessName?.trim() ?? '';
        const preferredBusiness = requestedBusiness.length > 0
            ? requestedBusiness
            : bindings.pharmacyBusinesses[0];
        const preferredNormalized = normalizeComparableText(preferredBusiness);
        const boundBusiness = bindings.pharmacyBusinesses.find((value) => normalizeComparableText(value) === preferredNormalized);
        if (!boundBusiness) {
            return res.status(403).json({
                error: 'Pharmacy business is not assigned to this shop profile.',
            });
        }
        moduleType = client_1.ModuleType.PHARMACY;
        sourceBusiness = boundBusiness;
    }
    else {
        if (!profile.activeModules.includes(client_1.ProModule.SHOPPING)) {
            return res.status(400).json({
                error: 'Shopping is not enabled for this shop profile.',
            });
        }
        if (!body.storeId || body.storeId.trim().length === 0) {
            return res.status(400).json({ error: 'Store is required.' });
        }
        const store = await db_1.prisma.shoppingStore.findUnique({
            where: { id: body.storeId },
            select: {
                id: true,
                name: true,
            },
        });
        if (!store) {
            return res.status(404).json({ error: 'Shopping store not found.' });
        }
        if (bindings.shoppingStoreIds.length === 0 ||
            !bindings.shoppingStoreIds.includes(store.id)) {
            return res.status(403).json({
                error: 'Store is not assigned to this shop profile.',
            });
        }
        moduleType = client_1.ModuleType.SHOPPING;
        shopId = store.id;
        sourceBusiness = store.name;
    }
    const categorySlug = await ensureUniqueSlug(`${body.categoryName.trim()}-${moduleType.toLowerCase()}`, async (candidate) => Boolean(await db_1.prisma.productCategory.findUnique({
        where: { slug: candidate },
        select: { id: true },
    })));
    const existingCategory = await db_1.prisma.productCategory.findFirst({
        where: {
            moduleType,
            name: {
                equals: body.categoryName.trim(),
                mode: 'insensitive',
            },
        },
    });
    const category = existingCategory ??
        (await db_1.prisma.productCategory.create({
            data: {
                id: (0, crypto_1.randomUUID)(),
                moduleType,
                name: body.categoryName.trim(),
                slug: categorySlug,
                active: true,
            },
        }));
    const primaryImageUrl = body.imageUrl?.trim() ?? '';
    const galleryImageUrls = (body.imageUrls ?? [])
        .map((value) => value.trim())
        .filter((value) => value.length > 0);
    const imageUrls = Array.from(new Set([
        ...galleryImageUrls,
        ...(primaryImageUrl.length > 0 ? [primaryImageUrl] : []),
    ]));
    const normalizeTextArray = (values) => (values ?? [])
        .map((value) => value.trim())
        .filter((value) => value.length > 0);
    const colors = normalizeTextArray(body.colors);
    const sizes = normalizeTextArray(body.sizes);
    const tags = normalizeTextArray(body.tags);
    const features = normalizeTextArray(body.features);
    const normalizedBrand = body.brand?.trim() || sourceBusiness;
    const normalizedBadge = body.badge?.trim() || null;
    const product = await db_1.prisma.product.create({
        data: {
            id: (0, crypto_1.randomUUID)(),
            moduleType,
            categoryId: category.id,
            shopId,
            name: body.name.trim(),
            brand: normalizedBrand,
            description: body.description.trim(),
            price: body.price,
            originalPrice: body.originalPrice ?? null,
            unit: body.unit?.trim() || null,
            imageUrlsJson: imageUrls,
            colorsJson: colors.length > 0 ? colors : undefined,
            sizesJson: sizes.length > 0 ? sizes : undefined,
            tagsJson: tags.length > 0 ? tags : undefined,
            featuresJson: features.length > 0 ? features : undefined,
            badge: normalizedBadge,
            dosage: body.dosage?.trim() || null,
            packageSize: body.packageSize?.trim() || null,
            requiresPrescription: body.requiresPrescription ?? false,
            inStock: body.inStock ?? true,
            isOrganic: body.isOrganic ?? false,
            metadata: {
                source: 'shop_dashboard',
                ...(shopId ? { shopId } : {}),
                shopName: sourceBusiness,
                sourceBusiness,
                categoryName: category.name,
                createdByProProfile: userId,
            },
        },
    });
    if (shopId != null) {
        const storeProducts = await db_1.prisma.product.findMany({
            where: {
                moduleType: client_1.ModuleType.SHOPPING,
                shopId,
            },
            select: {
                price: true,
            },
        });
        const prices = storeProducts
            .map((entry) => (0, serializers_1.toNumber)(entry.price))
            .filter((value) => value != null);
        await db_1.prisma.shoppingStore.update({
            where: { id: shopId },
            data: {
                minPrice: prices.length === 0 ? null : Math.min(...prices),
                maxPrice: prices.length === 0 ? null : Math.max(...prices),
            },
        });
    }
    res.status(201).json({
        id: product.id,
        module: requestedModule,
        name: product.name,
        shopId: product.shopId,
        businessName: sourceBusiness,
        category: category.name,
        price: (0, serializers_1.toNumber)(product.price),
        dosage: product.dosage,
        packageSize: product.packageSize,
        requiresPrescription: product.requiresPrescription,
        inStock: product.inStock,
    });
}));
router.get('/:userId/shopping-products', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const requestedStoreId = req.query.storeId?.toString().trim();
    const requestedModuleRaw = req.query.module?.toString().trim().toLowerCase();
    const requestedModule = requestedModuleRaw === 'pharmacy' ? 'pharmacy' : 'shopping';
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    if (requestedModule === 'pharmacy') {
        if (!profile.activeModules.includes(client_1.ProModule.PHARMACY)) {
            // Graceful empty response: the profile-management screen fetches both
            // shopping and pharmacy product lists for every shop profile, so a
            // food-only shop must get an empty payload here rather than a 400
            // that would fail the whole details load.
            return res.json({
                module: requestedModule,
                stores: [],
                products: [],
            });
        }
        if (bindings.pharmacyBusinesses.length === 0) {
            return res.json({
                module: requestedModule,
                stores: [],
                products: [],
            });
        }
        let allowedBusinesses = bindings.pharmacyBusinesses;
        if (requestedStoreId && requestedStoreId.length > 0) {
            const normalizedRequested = normalizeComparableText(requestedStoreId);
            const matchedBusiness = bindings.pharmacyBusinesses.find((value) => normalizeComparableText(value) === normalizedRequested);
            if (!matchedBusiness) {
                return res.status(403).json({
                    error: 'Pharmacy business is not assigned to this shop profile.',
                });
            }
            allowedBusinesses = [matchedBusiness];
        }
        const allowedBusinessSet = new Set(allowedBusinesses.map((value) => normalizeComparableText(value)));
        const productsRaw = await db_1.prisma.product.findMany({
            where: {
                moduleType: client_1.ModuleType.PHARMACY,
            },
            select: {
                id: true,
                name: true,
                brand: true,
                description: true,
                price: true,
                originalPrice: true,
                inStock: true,
                unit: true,
                badge: true,
                dosage: true,
                packageSize: true,
                requiresPrescription: true,
                imageUrlsJson: true,
                metadata: true,
                createdAt: true,
                updatedAt: true,
                category: {
                    select: {
                        name: true,
                    },
                },
            },
            orderBy: [{ updatedAt: 'desc' }],
        });
        const products = productsRaw
            .map((product) => {
            const metadata = product.metadata &&
                typeof product.metadata === 'object' &&
                !Array.isArray(product.metadata)
                ? product.metadata
                : null;
            const sourceBusiness = metadata?.sourceBusiness?.toString().trim() ?? '';
            return { product, sourceBusiness };
        })
            .filter(({ sourceBusiness }) => sourceBusiness.length > 0 &&
            allowedBusinessSet.has(normalizeComparableText(sourceBusiness)));
        const productCountByBusiness = new Map();
        for (const { sourceBusiness } of products) {
            const key = normalizeComparableText(sourceBusiness);
            productCountByBusiness.set(key, (productCountByBusiness.get(key) ?? 0) + 1);
        }
        return res.json({
            module: requestedModule,
            stores: allowedBusinesses.map((business) => ({
                id: business,
                name: business,
                isOpen: true,
                productCount: productCountByBusiness.get(normalizeComparableText(business)) ?? 0,
            })),
            products: products.map(({ product, sourceBusiness }) => ({
                id: product.id,
                storeId: sourceBusiness,
                storeName: sourceBusiness,
                name: product.name,
                brand: product.brand,
                description: product.description,
                categoryName: product.category?.name ?? 'Medicine',
                price: (0, serializers_1.toNumber)(product.price),
                originalPrice: (0, serializers_1.toNumber)(product.originalPrice),
                inStock: product.inStock,
                unit: product.unit,
                badge: product.badge,
                dosage: product.dosage,
                packageSize: product.packageSize,
                requiresPrescription: product.requiresPrescription,
                imageUrl: firstImageUrlFromJson(product.imageUrlsJson),
                createdAt: product.createdAt,
                updatedAt: product.updatedAt,
            })),
        });
    }
    if (!profile.activeModules.includes(client_1.ProModule.SHOPPING)) {
        // Same graceful-empty treatment as the pharmacy branch above: shop
        // profiles without the shopping module simply have no stores.
        return res.json({
            module: requestedModule,
            stores: [],
            products: [],
        });
    }
    if (bindings.shoppingStoreIds.length === 0) {
        return res.json({
            module: requestedModule,
            stores: [],
            products: [],
        });
    }
    if (requestedStoreId &&
        requestedStoreId.length > 0 &&
        !bindings.shoppingStoreIds.includes(requestedStoreId)) {
        return res
            .status(403)
            .json({ error: 'Store is not assigned to this shop profile.' });
    }
    const allowedStoreIds = requestedStoreId && requestedStoreId.length > 0
        ? [requestedStoreId]
        : bindings.shoppingStoreIds;
    const [stores, products] = await Promise.all([
        db_1.prisma.shoppingStore.findMany({
            where: { id: { in: bindings.shoppingStoreIds } },
            select: {
                id: true,
                name: true,
                isOpen: true,
            },
            orderBy: { name: 'asc' },
        }),
        db_1.prisma.product.findMany({
            where: {
                moduleType: client_1.ModuleType.SHOPPING,
                shopId: { in: allowedStoreIds },
            },
            select: {
                id: true,
                shopId: true,
                name: true,
                brand: true,
                description: true,
                price: true,
                originalPrice: true,
                inStock: true,
                unit: true,
                badge: true,
                dosage: true,
                packageSize: true,
                requiresPrescription: true,
                imageUrlsJson: true,
                createdAt: true,
                updatedAt: true,
                category: {
                    select: {
                        name: true,
                    },
                },
            },
            orderBy: [{ updatedAt: 'desc' }],
        }),
    ]);
    const storeNameById = new Map(stores.map((store) => [store.id, store.name]));
    const productCountByStoreId = new Map();
    for (const product of products) {
        const storeId = product.shopId;
        if (!storeId)
            continue;
        productCountByStoreId.set(storeId, (productCountByStoreId.get(storeId) ?? 0) + 1);
    }
    res.json({
        module: requestedModule,
        stores: stores.map((store) => ({
            id: store.id,
            name: store.name,
            isOpen: store.isOpen,
            productCount: productCountByStoreId.get(store.id) ?? 0,
        })),
        products: products.map((product) => ({
            id: product.id,
            storeId: product.shopId,
            storeName: product.shopId ? storeNameById.get(product.shopId) : null,
            name: product.name,
            brand: product.brand,
            description: product.description,
            categoryName: product.category?.name ?? 'General',
            price: (0, serializers_1.toNumber)(product.price),
            originalPrice: (0, serializers_1.toNumber)(product.originalPrice),
            inStock: product.inStock,
            unit: product.unit,
            badge: product.badge,
            dosage: product.dosage,
            packageSize: product.packageSize,
            requiresPrescription: product.requiresPrescription,
            imageUrl: firstImageUrlFromJson(product.imageUrlsJson),
            createdAt: product.createdAt,
            updatedAt: product.updatedAt,
        })),
    });
}));
router.patch('/:userId/shopping-products/:productId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const productId = (0, http_1.getParam)(req.params.productId, 'productId');
    const body = updateShoppingProductStockSchema.parse(req.body);
    const requestedModule = body.module === 'pharmacy' ? 'pharmacy' : 'shopping';
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    if (requestedModule === 'pharmacy' &&
        !profile.activeModules.includes(client_1.ProModule.PHARMACY)) {
        return res.status(400).json({
            error: 'Pharmacy is not enabled for this shop profile.',
        });
    }
    if (requestedModule === 'shopping' &&
        !profile.activeModules.includes(client_1.ProModule.SHOPPING)) {
        return res.status(400).json({
            error: 'Shopping is not enabled for this shop profile.',
        });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const product = await db_1.prisma.product.findUnique({
        where: { id: productId },
        select: {
            id: true,
            moduleType: true,
            shopId: true,
            metadata: true,
        },
    });
    const expectedModuleType = requestedModule === 'pharmacy' ? client_1.ModuleType.PHARMACY : client_1.ModuleType.SHOPPING;
    if (!product || product.moduleType !== expectedModuleType) {
        return res.status(404).json({
            error: requestedModule === 'pharmacy'
                ? 'Pharmacy medicine not found.'
                : 'Shopping product not found.',
        });
    }
    if (requestedModule === 'pharmacy') {
        const metadata = product.metadata &&
            typeof product.metadata === 'object' &&
            !Array.isArray(product.metadata)
            ? product.metadata
            : null;
        const sourceBusiness = metadata?.sourceBusiness?.toString().trim() ?? '';
        const isBound = sourceBusiness.length > 0 &&
            bindings.pharmacyBusinesses.some((value) => normalizeComparableText(value) ===
                normalizeComparableText(sourceBusiness));
        if (!isBound) {
            return res
                .status(403)
                .json({ error: 'Medicine is not assigned to this shop profile.' });
        }
    }
    else if (!product.shopId ||
        !bindings.shoppingStoreIds.includes(product.shopId)) {
        return res
            .status(403)
            .json({ error: 'Product is not assigned to this shop profile.' });
    }
    const updated = await db_1.prisma.product.update({
        where: { id: product.id },
        data: {
            inStock: body.inStock,
        },
        select: {
            id: true,
            inStock: true,
        },
    });
    res.json({
        id: updated.id,
        module: requestedModule,
        inStock: updated.inStock,
    });
}));
router.post('/:userId/shop-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateShopAvailabilitySchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return res.status(404).json({ error: 'Shop pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    if (body.module === 'shopping') {
        if (bindings.shoppingStoreIds.length === 0 ||
            !bindings.shoppingStoreIds.includes(body.targetId)) {
            return res.status(403).json({ error: 'Store is not assigned to this shop profile.' });
        }
        const store = await db_1.prisma.shoppingStore.update({
            where: { id: body.targetId },
            data: { isOpen: body.enabled },
        });
        return res.json({
            module: body.module,
            id: store.id,
            enabled: store.isOpen,
        });
    }
    if (body.module === 'food') {
        if (bindings.restaurantIds.length === 0 ||
            !bindings.restaurantIds.includes(body.targetId)) {
            return res.status(403).json({ error: 'Restaurant is not assigned to this shop profile.' });
        }
        const restaurant = await db_1.prisma.restaurant.update({
            where: { id: body.targetId },
            data: { isOpen: body.enabled },
        });
        return res.json({
            module: body.module,
            id: restaurant.id,
            enabled: restaurant.isOpen,
        });
    }
    const product = await db_1.prisma.product.findUnique({
        where: { id: body.targetId },
        select: {
            id: true,
            metadata: true,
        },
    });
    const metadata = product?.metadata &&
        typeof product.metadata === 'object' &&
        !Array.isArray(product.metadata)
        ? product.metadata
        : null;
    const sourceBusiness = metadata?.sourceBusiness?.toString();
    if (product == null ||
        sourceBusiness == null ||
        !bindings.pharmacyBusinesses.includes(sourceBusiness)) {
        return res.status(403).json({ error: 'Pharmacy item is not assigned to this shop profile.' });
    }
    const updatedProduct = await db_1.prisma.product.update({
        where: { id: body.targetId },
        data: { inStock: body.enabled },
    });
    res.json({
        module: body.module,
        id: updatedProduct.id,
        enabled: updatedProduct.inStock,
    });
}));
router.get('/:userId/provider-bindings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const canServices = hydratedProfile.activeModules.includes(client_1.ProModule.SERVICES);
    const canLaundry = hydratedProfile.activeModules.includes(client_1.ProModule.LAUNDRY);
    const [serviceCandidates, laundryCandidates] = await Promise.all([
        !canServices
            ? Promise.resolve([])
            : db_1.prisma.homeServiceProvider.findMany({
                select: {
                    id: true,
                    name: true,
                    title: true,
                    isAvailable: true,
                    category: {
                        select: {
                            name: true,
                            slug: true,
                        },
                    },
                },
                orderBy: [{ isAvailable: 'desc' }, { rating: 'desc' }, { name: 'asc' }],
                take: 200,
            }),
        !canLaundry
            ? Promise.resolve([])
            : db_1.prisma.laundryService.findMany({
                select: {
                    id: true,
                    name: true,
                    active: true,
                },
                orderBy: [{ active: 'desc' }, { name: 'asc' }],
                take: 200,
            }),
    ]);
    res.json({
        bindings: {
            providerIds: bindings.providerIds,
            laundryServiceIds: bindings.laundryServiceIds,
        },
        services: serviceCandidates.map((provider) => ({
            id: provider.id,
            name: provider.name,
            title: provider.title,
            categoryName: provider.category.name,
            categorySlug: provider.category.slug,
            enabled: provider.isAvailable,
            isBound: bindings.providerIds.includes(provider.id),
        })),
        laundry: laundryCandidates.map((service) => ({
            id: service.id,
            name: service.name,
            enabled: service.active,
            isBound: bindings.laundryServiceIds.includes(service.id),
        })),
    });
}));
router.post('/:userId/provider-bindings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateProviderBindingsSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const existingBindings = normalizeBindings(hydratedProfile.bindings);
    const sanitizedOverrides = await sanitizeProviderBindingOverrides(hydratedProfile.activeModules, body);
    const nextBindings = {
        ...existingBindings,
        providerIds: body.providerIds === undefined
            ? existingBindings.providerIds
            : mergeStringLists([], sanitizedOverrides.providerIds),
        laundryServiceIds: body.laundryServiceIds === undefined
            ? existingBindings.laundryServiceIds
            : mergeStringLists([], sanitizedOverrides.laundryServiceIds),
    };
    const ownedLaundryServiceIds = await syncLaundryOwnership(hydratedProfile.userId, hydratedProfile.type, hydratedProfile.activeModules, nextBindings);
    const updated = await db_1.prisma.proProfile.update({
        where: { id: hydratedProfile.id },
        data: {
            bindings: {
                ...nextBindings,
                laundryServiceIds: ownedLaundryServiceIds,
            },
        },
    });
    const normalized = normalizeBindings(updated.bindings);
    res.json({
        providerIds: normalized.providerIds,
        laundryServiceIds: normalized.laundryServiceIds,
    });
}));
router.get('/:userId/provider-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const canServices = hydratedProfile.activeModules.includes(client_1.ProModule.SERVICES);
    const canLaundry = hydratedProfile.activeModules.includes(client_1.ProModule.LAUNDRY);
    const [providers, laundryServices] = await Promise.all([
        !canServices || bindings.providerIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.homeServiceProvider.findMany({
                where: { id: { in: bindings.providerIds } },
                select: {
                    id: true,
                    name: true,
                    title: true,
                    servicesJson: true,
                    isAvailable: true,
                },
                orderBy: { name: 'asc' },
            }),
        !canLaundry || bindings.laundryServiceIds.length === 0
            ? Promise.resolve([])
            : db_1.prisma.laundryService.findMany({
                where: { id: { in: bindings.laundryServiceIds } },
                select: {
                    id: true,
                    name: true,
                    description: true,
                    price: true,
                    unit: true,
                    iconUrl: true,
                    bookingConfigJson: true,
                    active: true,
                },
                orderBy: { name: 'asc' },
            }),
    ]);
    res.json({
        services: providers.map((provider) => {
            const normalizedServices = normalizeStringList(provider.servicesJson).filter((service) => service.trim().length > 0);
            const orderedServices = [...normalizedServices].reverse();
            const overflowCount = Math.max(0, orderedServices.length - 5);
            const detailsParts = orderedServices.slice(1, 5);
            if (overflowCount > 0) {
                detailsParts.push(`+${overflowCount} more`);
            }
            return {
                id: provider.id,
                name: orderedServices[0] ||
                    provider.title?.trim() ||
                    provider.name?.trim() ||
                    'Service Listing',
                details: detailsParts.length > 0 ? detailsParts.join(' • ') : null,
                enabled: provider.isAvailable,
            };
        }),
        laundry: laundryServices.map((service) => {
            const price = (0, serializers_1.toNumber)(service.price) ?? 0;
            const priceLabel = Number.isInteger(price)
                ? price.toString()
                : price.toFixed(2);
            const description = service.description.trim();
            const bookingConfig = normalizeLaundryServiceBookingConfig(service.bookingConfigJson, service.bookingConfigJson == null
                ? unconfiguredLaundryServiceBookingConfig(price)
                : defaultLaundryServiceBookingConfig(price));
            return {
                id: service.id,
                name: service.name,
                description,
                price,
                unit: service.unit,
                iconUrl: service.iconUrl,
                bookingConfig,
                details: description.length > 0
                    ? `$${priceLabel} / ${service.unit} • ${bookingConfig.itemCatalog.length} items • ${bookingConfig.pickupSlots.length} slots • ${description}`
                    : `$${priceLabel} / ${service.unit} • ${bookingConfig.itemCatalog.length} items • ${bookingConfig.pickupSlots.length} slots`,
                enabled: service.active,
            };
        }),
    });
}));
router.post('/:userId/provider-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateProviderAvailabilitySchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const canServices = hydratedProfile.activeModules.includes(client_1.ProModule.SERVICES);
    const canLaundry = hydratedProfile.activeModules.includes(client_1.ProModule.LAUNDRY);
    if (body.module === 'services') {
        if (!canServices) {
            return res.status(403).json({ error: 'Services module is not enabled for this profile.' });
        }
        if (bindings.providerIds.length === 0 ||
            !bindings.providerIds.includes(body.targetId)) {
            return res.status(403).json({ error: 'Provider is not assigned to this profile.' });
        }
        const provider = await db_1.prisma.homeServiceProvider.update({
            where: { id: body.targetId },
            data: { isAvailable: body.enabled },
        });
        return res.json({
            module: body.module,
            id: provider.id,
            enabled: provider.isAvailable,
        });
    }
    if (!canLaundry) {
        return res.status(403).json({ error: 'Laundry module is not enabled for this profile.' });
    }
    if (bindings.laundryServiceIds.length === 0 ||
        !bindings.laundryServiceIds.includes(body.targetId)) {
        return res.status(403).json({ error: 'Laundry service is not assigned to this profile.' });
    }
    const service = await db_1.prisma.laundryService.update({
        where: { id: body.targetId },
        data: { active: body.enabled },
    });
    res.json({
        module: body.module,
        id: service.id,
        enabled: service.active,
    });
}));
router.get('/:userId/doctor-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    if (bindings.doctorIds.length === 0) {
        return res.json([]);
    }
    const doctors = await db_1.prisma.doctor.findMany({
        where: { id: { in: bindings.doctorIds } },
        select: {
            id: true,
            name: true,
            specialty: true,
            isAvailable: true,
        },
        orderBy: { name: 'asc' },
    });
    res.json(doctors.map((doctor) => ({
        id: doctor.id,
        name: doctor.name,
        specialty: doctor.specialty,
        enabled: doctor.isAvailable,
    })));
}));
router.post('/:userId/doctor-availability', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateDoctorAvailabilitySchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    if (bindings.doctorIds.length === 0 ||
        !bindings.doctorIds.includes(body.doctorId)) {
        return res.status(403).json({ error: 'Doctor is not assigned to this profile.' });
    }
    const doctor = await db_1.prisma.doctor.update({
        where: { id: body.doctorId },
        data: { isAvailable: body.enabled },
    });
    res.json({
        id: doctor.id,
        enabled: doctor.isAvailable,
    });
}));
router.get('/:userId/provider-settings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    const providers = bindings.providerIds.length === 0
        ? []
        : await db_1.prisma.homeServiceProvider.findMany({
            where: { id: { in: bindings.providerIds } },
            select: {
                id: true,
                name: true,
                title: true,
                location: true,
                contactPhone: true,
                responseTime: true,
                imageUrl: true,
                servicesJson: true,
                bookingModesJson: true,
                availabilityJson: true,
                category: {
                    select: {
                        slug: true,
                    },
                },
            },
            orderBy: { name: 'asc' },
        });
    res.json(providers.map((provider) => ({
        id: provider.id,
        name: provider.name,
        title: provider.title,
        location: provider.location,
        contactPhone: provider.contactPhone,
        responseTime: provider.responseTime,
        imageUrl: provider.imageUrl,
        categorySlug: provider.category?.slug ?? null,
        services: normalizeStringList(provider.servicesJson),
        bookingModes: normalizeStringList(provider.bookingModesJson),
        availability: normalizeHours(provider.availabilityJson, {
            weekdays: '08:00 AM - 06:00 PM',
            saturday: '09:00 AM - 02:00 PM',
            sunday: 'Closed',
        }),
        serviceZone: serviceZoneFromAvailabilityJson(provider.availabilityJson),
        houseHelpConfig: houseHelpConfigFromAvailabilityJson(provider.availabilityJson),
    })));
}));
router.post('/:userId/provider-settings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateProviderSettingsSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.PROVIDER) {
        return res.status(404).json({ error: 'Provider pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    if (bindings.providerIds.length === 0 ||
        !bindings.providerIds.includes(body.providerId)) {
        return res.status(403).json({ error: 'Provider is not assigned to this profile.' });
    }
    const currentProvider = await db_1.prisma.homeServiceProvider.findUnique({
        where: { id: body.providerId },
        select: {
            availabilityJson: true,
            category: {
                select: {
                    slug: true,
                },
            },
        },
    });
    const serviceZoneInput = isHouseHelpCategorySlug(currentProvider?.category?.slug)
        ? capServiceZoneRadiusForHouseHelp(body.serviceZone)
        : body.serviceZone;
    const provider = await db_1.prisma.homeServiceProvider.update({
        where: { id: body.providerId },
        data: {
            location: body.location == null ? undefined : body.location.trim() || null,
            contactPhone: body.contactPhone == null
                ? undefined
                : body.contactPhone.trim() || null,
            responseTime: body.responseTime == null
                ? undefined
                : body.responseTime.trim() || null,
            imageUrl: body.imageUrl == null ? undefined : body.imageUrl.trim() || null,
            servicesJson: body.services == null ? undefined : normalizeStringList(body.services),
            bookingModesJson: body.bookingModes == null
                ? undefined
                : normalizeStringList(body.bookingModes),
            availabilityJson: body.availability == null &&
                serviceZoneInput == null &&
                body.houseHelpConfig == null
                ? undefined
                : normalizeProviderAvailabilityJson({
                    current: currentProvider?.availabilityJson,
                    availability: body.availability,
                    serviceZone: serviceZoneInput,
                    houseHelpConfig: body.houseHelpConfig,
                }),
        },
        select: {
            id: true,
            name: true,
            title: true,
            location: true,
            contactPhone: true,
            responseTime: true,
            imageUrl: true,
            servicesJson: true,
            bookingModesJson: true,
            availabilityJson: true,
        },
    });
    res.json({
        id: provider.id,
        name: provider.name,
        title: provider.title,
        location: provider.location,
        contactPhone: provider.contactPhone,
        responseTime: provider.responseTime,
        imageUrl: provider.imageUrl,
        services: normalizeStringList(provider.servicesJson),
        bookingModes: normalizeStringList(provider.bookingModesJson),
        availability: normalizeHours(provider.availabilityJson, {
            weekdays: '08:00 AM - 06:00 PM',
            saturday: '09:00 AM - 02:00 PM',
            sunday: 'Closed',
        }),
        serviceZone: serviceZoneFromAvailabilityJson(provider.availabilityJson),
        houseHelpConfig: houseHelpConfigFromAvailabilityJson(provider.availabilityJson),
    });
}));
router.get('/:userId/doctor-settings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    if (bindings.doctorIds.length === 0) {
        return res.json([]);
    }
    const doctors = await db_1.prisma.doctor.findMany({
        where: { id: { in: bindings.doctorIds } },
        select: {
            id: true,
            name: true,
            specialty: true,
            imageUrl: true,
            location: true,
            contactPhone: true,
            contactWhatsApp: true,
            careModesJson: true,
            workingHoursJson: true,
        },
        orderBy: { name: 'asc' },
    });
    res.json(doctors.map((doctor) => ({
        id: doctor.id,
        name: doctor.name,
        specialty: doctor.specialty,
        imageUrl: doctor.imageUrl,
        location: doctor.location,
        contactPhone: doctor.contactPhone,
        contactWhatsApp: doctor.contactWhatsApp,
        careModes: normalizeStringList(doctor.careModesJson),
        workingHours: normalizeHours(doctor.workingHoursJson, {
            monday: '09:00 AM - 05:00 PM',
            tuesday: '09:00 AM - 05:00 PM',
            wednesday: '09:00 AM - 05:00 PM',
            thursday: '09:00 AM - 05:00 PM',
            friday: '09:00 AM - 05:00 PM',
            saturday: '10:00 AM - 02:00 PM',
            sunday: 'Closed',
        }),
    })));
}));
router.post('/:userId/doctor-settings', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateDoctorSettingsSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.DOCTOR) {
        return res.status(404).json({ error: 'Doctor pro profile not found.' });
    }
    const bindings = normalizeBindings(profile.bindings);
    const isNewDoctor = bindings.doctorIds.length === 0 ||
        !bindings.doctorIds.includes(body.doctorId);
    const doctor = await db_1.prisma.doctor.upsert({
        where: { id: body.doctorId },
        create: {
            id: body.doctorId,
            name: profile.businessName,
            consultationFee: 0,
            imageUrl: body.imageUrl == null ? null : body.imageUrl.trim() || null,
            location: body.location == null ? null : body.location.trim() || null,
            contactPhone: body.contactPhone == null ? null : body.contactPhone.trim() || null,
            contactWhatsApp: body.contactWhatsApp == null ? null : body.contactWhatsApp.trim() || null,
            careModesJson: body.careModes == null ? undefined : normalizeStringList(body.careModes),
            servicesJson: body.services == null ? undefined : normalizeStringList(body.services),
            specialty: body.specialty == null ? 'General Practice' : body.specialty.trim() || 'General Practice',
            workingHoursJson: body.workingHours == null ? undefined : normalizeHours(body.workingHours, { monday: '09:00 AM - 05:00 PM', tuesday: '09:00 AM - 05:00 PM', wednesday: '09:00 AM - 05:00 PM', thursday: '09:00 AM - 05:00 PM', friday: '09:00 AM - 05:00 PM', saturday: '10:00 AM - 02:00 PM', sunday: 'Closed' }),
        },
        update: {
            imageUrl: body.imageUrl == null ? undefined : body.imageUrl.trim() || null,
            location: body.location == null ? undefined : body.location.trim() || null,
            contactPhone: body.contactPhone == null
                ? undefined
                : body.contactPhone.trim() || null,
            contactWhatsApp: body.contactWhatsApp == null
                ? undefined
                : body.contactWhatsApp.trim() || null,
            careModesJson: body.careModes == null
                ? undefined
                : normalizeStringList(body.careModes),
            servicesJson: body.services == null
                ? undefined
                : normalizeStringList(body.services),
            specialty: body.specialty == null
                ? undefined
                : body.specialty.trim() || undefined,
            workingHoursJson: body.workingHours == null
                ? undefined
                : normalizeHours(body.workingHours, {
                    monday: '09:00 AM - 05:00 PM',
                    tuesday: '09:00 AM - 05:00 PM',
                    wednesday: '09:00 AM - 05:00 PM',
                    thursday: '09:00 AM - 05:00 PM',
                    friday: '09:00 AM - 05:00 PM',
                    saturday: '10:00 AM - 02:00 PM',
                    sunday: 'Closed',
                }),
        },
        select: {
            id: true,
            name: true,
            specialty: true,
            imageUrl: true,
            location: true,
            contactPhone: true,
            contactWhatsApp: true,
            careModesJson: true,
            workingHoursJson: true,
        },
    });
    if (isNewDoctor) {
        await db_1.prisma.proProfile.update({
            where: { id: profile.id },
            data: {
                bindings: {
                    ...bindings,
                    doctorIds: [...bindings.doctorIds, doctor.id],
                },
            },
        });
    }
    res.json({
        id: doctor.id,
        name: doctor.name,
        specialty: doctor.specialty,
        imageUrl: doctor.imageUrl,
        location: doctor.location,
        contactPhone: doctor.contactPhone,
        contactWhatsApp: doctor.contactWhatsApp,
        careModes: normalizeStringList(doctor.careModesJson),
        workingHours: normalizeHours(doctor.workingHoursJson, {
            monday: '09:00 AM - 05:00 PM',
            tuesday: '09:00 AM - 05:00 PM',
            wednesday: '09:00 AM - 05:00 PM',
            thursday: '09:00 AM - 05:00 PM',
            friday: '09:00 AM - 05:00 PM',
            saturday: '10:00 AM - 02:00 PM',
            sunday: 'Closed',
        }),
    });
}));
router.post('/:userId/avatar', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateProAvatarSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
        select: { id: true, accountId: true },
    });
    if (!profile) {
        return res.status(404).json({ error: 'Pro profile not found.' });
    }
    const avatarUrl = body.avatarUrl?.trim() || null;
    const updatedProfile = await db_1.prisma.$transaction(async (tx) => {
        const nextProfile = await tx.proProfile.update({
            where: { userId },
            data: { avatarUrl },
        });
        if (profile.accountId != null) {
            await tx.proAccount.update({
                where: { id: profile.accountId },
                data: { avatarUrl },
            });
        }
        await tx.user.update({
            where: { id: userId },
            data: { avatarUrl },
        });
        return nextProfile;
    });
    res.json(serializeProProfile(updatedProfile));
}));
router.post('/:userId/online-status', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const body = updateOnlineStatusSchema.parse(req.body);
    const profile = await db_1.prisma.proProfile.update({
        where: { userId },
        data: { isOnline: body.isOnline },
    });
    res.json(serializeProProfile(profile));
}));
router.get('/:userId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile) {
        return res.status(404).json({ error: 'Pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    res.json(serializeProProfile(hydratedProfile));
}));
router.get('/:userId/dashboard', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const profile = await db_1.prisma.proProfile.findUnique({
        where: { userId },
    });
    if (!profile) {
        return res.status(404).json({ error: 'Pro profile not found.' });
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const dashboard = await buildDashboard(hydratedProfile);
    res.json({
        profile: serializeProProfile(hydratedProfile),
        ...dashboard,
    });
}));
router.post('/', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const body = proProfileSchema.parse(req.body);
    const user = await db_1.prisma.user.findUnique({
        where: { id: body.userId },
    });
    if (!user) {
        return res.status(404).json({ error: 'User not found.' });
    }
    const resolvedBindingsRaw = await resolveBindings(body.businessName, body.activeModules);
    const resolvedBindings = normalizeResolvedBindingsForProfileType(body.type, resolvedBindingsRaw);
    const ownedLaundryServiceIds = await syncLaundryOwnership(body.userId, body.type, body.activeModules, resolvedBindings);
    const bindings = {
        ...resolvedBindings,
        laundryServiceIds: ownedLaundryServiceIds,
    };
    const profile = await db_1.prisma.proProfile.upsert({
        where: { userId: body.userId },
        create: {
            userId: body.userId,
            type: body.type,
            activeModules: body.activeModules,
            businessName: body.businessName,
            avatarUrl: body.avatarUrl?.trim() || null,
            bindings,
            isOnline: body.isOnline ?? true,
            isVerified: body.isVerified ?? false,
        },
        update: {
            type: body.type,
            activeModules: body.activeModules,
            businessName: body.businessName,
            avatarUrl: body.avatarUrl?.trim() || null,
            bindings,
            isOnline: body.isOnline ?? true,
            isVerified: body.isVerified ?? false,
        },
    });
    res.status(201).json(serializeProProfile(profile));
}));
// ──────────────────────────────────────────────────────────────────────
// Restaurant menu management (categories + items) for FOOD-module SHOP
// pro profiles. Mirrors the shopping-products authorization pattern:
// the profile must be type SHOP with FOOD active, and every write is
// scoped to the restaurant(s) matched via bindings.restaurantIds.
// ──────────────────────────────────────────────────────────────────────
const menuCategoryUpsertSchema = zod_1.z.object({
    name: zod_1.z.string().trim().min(1),
    sortOrder: zod_1.z.coerce.number().int().optional(),
});
const customizationOptionSchema = zod_1.z.object({
    id: zod_1.z.string().trim().min(1),
    name: zod_1.z.string().trim().min(1),
    priceDelta: zod_1.z.coerce.number().optional().default(0),
});
const customizationGroupSchema = zod_1.z.object({
    id: zod_1.z.string().trim().min(1),
    name: zod_1.z.string().trim().min(1),
    type: zod_1.z.enum(['single', 'multiple']).optional().default('single'),
    required: zod_1.z.boolean().optional().default(false),
    maxSelections: zod_1.z.coerce.number().int().optional(),
    options: zod_1.z.array(customizationOptionSchema).default([]),
});
const menuItemUpsertSchema = zod_1.z.object({
    restaurantId: zod_1.z.string().trim().optional(),
    categoryId: zod_1.z.string().trim().nullable().optional(),
    name: zod_1.z.string().trim().min(1),
    description: zod_1.z.string().trim().optional().default(''),
    price: zod_1.z.coerce.number().nonnegative(),
    imageUrl: zod_1.z.string().trim().optional().nullable(),
    isPopular: zod_1.z.boolean().optional(),
    isAvailable: zod_1.z.boolean().optional(),
    customizationGroups: zod_1.z.array(customizationGroupSchema).optional().default([]),
});
async function requireFoodShopProfile(userId) {
    const profile = await db_1.prisma.proProfile.findUnique({ where: { userId } });
    if (!profile || profile.type !== client_1.ProProfileType.SHOP) {
        return {
            ok: false,
            status: 404,
            body: { error: 'Shop pro profile not found.' },
        };
    }
    if (!profile.activeModules.includes(client_1.ProModule.FOOD)) {
        return {
            ok: false,
            status: 400,
            body: { error: 'Food is not enabled for this shop profile.' },
        };
    }
    const hydratedProfile = await hydrateProfileBindingsIfMissing(profile);
    const bindings = normalizeBindings(hydratedProfile.bindings);
    if (bindings.restaurantIds.length === 0) {
        return {
            ok: false,
            status: 403,
            body: {
                error: 'No matching restaurant is currently bound to this profile. Update the pro profile business name to match the real restaurant listing.',
            },
        };
    }
    return { ok: true, profile, restaurantIds: bindings.restaurantIds };
}
// GET /pro/:userId/restaurant-menu — the bound restaurant(s), categories and items.
router.get('/:userId/restaurant-menu', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const restaurants = await db_1.prisma.restaurant.findMany({
        where: { id: { in: auth.restaurantIds } },
        include: {
            menuCategories: { orderBy: { sortOrder: 'asc' } },
            menuItems: { orderBy: { name: 'asc' } },
        },
    });
    res.json({
        restaurants: restaurants.map((restaurant) => ({
            id: restaurant.id,
            name: restaurant.name,
            categories: restaurant.menuCategories.map((category) => ({
                id: category.id,
                name: category.name,
                sortOrder: category.sortOrder,
            })),
            items: restaurant.menuItems.map((item) => ({
                id: item.id,
                categoryId: item.categoryId,
                name: item.name,
                description: item.description,
                price: (0, serializers_1.toNumber)(item.price),
                imageUrl: item.imageUrl,
                isPopular: item.isPopular,
                isAvailable: item.isAvailable,
                customizations: item.customizationsJson ?? [],
            })),
        })),
    });
}));
// POST /pro/:userId/restaurant-menu/categories
router.post('/:userId/restaurant-menu/categories', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const body = menuCategoryUpsertSchema.parse(req.body);
    const restaurantId = req.body.restaurantId ?? auth.restaurantIds[0];
    if (!auth.restaurantIds.includes(restaurantId)) {
        return res.status(403).json({ error: 'Restaurant is not bound to this profile.' });
    }
    const category = await db_1.prisma.restaurantMenuCategory.create({
        data: {
            restaurantId,
            name: body.name,
            sortOrder: body.sortOrder ?? 0,
        },
    });
    res.status(201).json(category);
}));
// PATCH /pro/:userId/restaurant-menu/categories/:categoryId
router.patch('/:userId/restaurant-menu/categories/:categoryId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const categoryId = (0, http_1.getParam)(req.params.categoryId, 'categoryId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const body = menuCategoryUpsertSchema.partial().parse(req.body);
    const existing = await db_1.prisma.restaurantMenuCategory.findUnique({
        where: { id: categoryId },
    });
    if (!existing || !auth.restaurantIds.includes(existing.restaurantId)) {
        return res.status(404).json({ error: 'Menu category not found.' });
    }
    const category = await db_1.prisma.restaurantMenuCategory.update({
        where: { id: categoryId },
        data: {
            name: body.name ?? undefined,
            sortOrder: body.sortOrder ?? undefined,
        },
    });
    res.json(category);
}));
// DELETE /pro/:userId/restaurant-menu/categories/:categoryId
// Items in this category are NOT deleted — they fall back to "uncategorized"
// (see categoryId's onDelete: SetNull in schema.prisma) rather than being lost.
router.delete('/:userId/restaurant-menu/categories/:categoryId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const categoryId = (0, http_1.getParam)(req.params.categoryId, 'categoryId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const existing = await db_1.prisma.restaurantMenuCategory.findUnique({
        where: { id: categoryId },
    });
    if (!existing || !auth.restaurantIds.includes(existing.restaurantId)) {
        return res.status(404).json({ error: 'Menu category not found.' });
    }
    await db_1.prisma.restaurantMenuCategory.delete({ where: { id: categoryId } });
    res.json({ success: true });
}));
// POST /pro/:userId/restaurant-menu/items
router.post('/:userId/restaurant-menu/items', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const body = menuItemUpsertSchema.parse(req.body);
    const restaurantId = body.restaurantId ?? auth.restaurantIds[0];
    if (!auth.restaurantIds.includes(restaurantId)) {
        return res.status(403).json({ error: 'Restaurant is not bound to this profile.' });
    }
    if (body.categoryId) {
        const category = await db_1.prisma.restaurantMenuCategory.findUnique({
            where: { id: body.categoryId },
        });
        if (!category || category.restaurantId !== restaurantId) {
            return res.status(400).json({ error: 'Menu category does not belong to this restaurant.' });
        }
    }
    const item = await db_1.prisma.restaurantMenuItem.create({
        data: {
            id: (0, crypto_1.randomUUID)(),
            restaurantId,
            categoryId: body.categoryId ?? null,
            name: body.name,
            description: body.description ?? '',
            price: new client_1.Prisma.Decimal(body.price),
            imageUrl: body.imageUrl ?? null,
            isPopular: body.isPopular ?? false,
            isAvailable: body.isAvailable ?? true,
            customizationsJson: body.customizationGroups.length > 0
                ? { groups: body.customizationGroups }
                : [],
        },
    });
    res.status(201).json({
        ...item,
        price: (0, serializers_1.toNumber)(item.price),
        customizations: item.customizationsJson ?? [],
    });
}));
// PATCH /pro/:userId/restaurant-menu/items/:itemId
router.patch('/:userId/restaurant-menu/items/:itemId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const itemId = (0, http_1.getParam)(req.params.itemId, 'itemId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const existing = await db_1.prisma.restaurantMenuItem.findUnique({ where: { id: itemId } });
    if (!existing || !auth.restaurantIds.includes(existing.restaurantId)) {
        return res.status(404).json({ error: 'Menu item not found.' });
    }
    const body = menuItemUpsertSchema.partial().parse(req.body);
    if (body.categoryId) {
        const category = await db_1.prisma.restaurantMenuCategory.findUnique({
            where: { id: body.categoryId },
        });
        if (!category || category.restaurantId !== existing.restaurantId) {
            return res.status(400).json({ error: 'Menu category does not belong to this restaurant.' });
        }
    }
    const item = await db_1.prisma.restaurantMenuItem.update({
        where: { id: itemId },
        data: {
            categoryId: body.categoryId === undefined ? undefined : body.categoryId,
            name: body.name ?? undefined,
            description: body.description ?? undefined,
            price: body.price === undefined ? undefined : new client_1.Prisma.Decimal(body.price),
            imageUrl: body.imageUrl === undefined ? undefined : body.imageUrl,
            isPopular: body.isPopular ?? undefined,
            isAvailable: body.isAvailable ?? undefined,
            customizationsJson: body.customizationGroups === undefined
                ? undefined
                : body.customizationGroups.length > 0
                    ? { groups: body.customizationGroups }
                    : [],
        },
    });
    res.json({
        ...item,
        price: (0, serializers_1.toNumber)(item.price),
        customizations: item.customizationsJson ?? [],
    });
}));
// DELETE /pro/:userId/restaurant-menu/items/:itemId
router.delete('/:userId/restaurant-menu/items/:itemId', (0, async_handler_1.asyncHandler)(async (req, res) => {
    const userId = (0, http_1.getParam)(req.params.userId, 'userId');
    const itemId = (0, http_1.getParam)(req.params.itemId, 'itemId');
    const auth = await requireFoodShopProfile(userId);
    if (!auth.ok) {
        return res.status(auth.status).json(auth.body);
    }
    const existing = await db_1.prisma.restaurantMenuItem.findUnique({ where: { id: itemId } });
    if (!existing || !auth.restaurantIds.includes(existing.restaurantId)) {
        return res.status(404).json({ error: 'Menu item not found.' });
    }
    await db_1.prisma.restaurantMenuItem.delete({ where: { id: itemId } });
    res.json({ success: true });
}));
exports.default = router;
